#!/usr/bin/env bash
# Claude Code PreToolUse hook (matcher: Bash) -- blocks destructive git before it runs.
# stdin: hook JSON ({.tool_input.command}); exit 2 + stderr = block, the model
# reads the reason. Escape hatch: FLOWKIT_GIT_GUARD=off passes with a warning.
set -uo pipefail

RAW="$(cat 2>/dev/null || true)"
[[ -n "$RAW" ]] || exit 0

if command -v jq >/dev/null 2>&1; then
  CMD="$(printf '%s' "$RAW" | jq -r '.tool_input.command // empty' 2>/dev/null || true)"
else
  CMD="$(printf '%s' "$RAW" | python3 -c '
import json, sys
try:
    print(json.load(sys.stdin).get("tool_input", {}).get("command", ""))
except Exception:
    pass
' 2>/dev/null || true)"
fi
[[ -n "${CMD:-}" ]] || exit 0

# Newlines become ';' so a bypass on line 2+ anchors like after ';' (bash =~ ^ is
# start of string). Heredoc bodies are data and dropped, unless they feed a shell.
CMD="$(printf '%s\n' "$CMD" | awk '
  skip { t = $0; if (dash) sub(/^\t+/, "", t); if (t == word) skip = 0; next }
  { print }
  match($0, /<<-?[ \t]*["\047]?[A-Za-z_][A-Za-z0-9_]*["\047]?/) {
    if ($0 ~ /(^|[ \t|;&(])(ba|z|da|k)?sh([ \t]|$)/) next
    h = substr($0, RSTART, RLENGTH); dash = (h ~ /^<<-/)
    sub(/^<<-?[ \t]*/, "", h); gsub(/["\047]/, "", h); word = h; skip = 1
  }')"
CMD="$(printf '%s' "$CMD" | tr '\n\r' ';;')"

# Bypass vars are checked with quoted spans stripped: text inside quotes (a grep
# pattern, a PR body) is data. Each quote becomes a space to keep token boundaries.
strip_quotes() {
  local s="$1" out="" i c q=""
  for (( i = 0; i < ${#s}; i++ )); do
    c="${s:i:1}"
    if [[ -n "$q" ]]; then
      [[ "$c" == "$q" ]] && q=""
      continue
    fi
    case "$c" in
      \'|\") q="$c"; out+=" " ;;
      *)     out+="$c" ;;
    esac
  done
  printf '%s' "$out"
}
CMD_NOQ="$(strip_quotes "$CMD")"

# Flag and refspec checks read quoted single tokens as bare ("+main", "core.hooksPath=x") but
# blank quoted text with spaces (a PR body, a push option); an empty '' becomes a value.
unquote_tokens() {
  local s="$1" out="" seg="" i c q=""
  for (( i = 0; i < ${#s}; i++ )); do
    c="${s:i:1}"
    if [[ -n "$q" ]]; then
      if [[ "$c" == "$q" ]]; then
        q=""
        if [[ -z "$seg" ]]; then out+="_"; elif [[ "$seg" =~ [[:space:]] ]]; then out+=" "; else out+="$seg"; fi
        seg=""
      else seg+="$c"; fi
      continue
    fi
    case "$c" in
      \'|\") q="$c" ;;
      *)     out+="$c" ;;
    esac
  done
  printf '%s' "$out"
}
CMD_TOK="$(unquote_tokens "$CMD")"

# Bypass vars count only in assignment position: command start, after env/export or
# other VAR=val words, or after do/then/else/{ (the escape hatch must work in loops).
re_assign_pre='(^|[;&|({]|[[:space:]](do|then|else)[[:space:]])[[:space:]]*((env|export)[[:space:]]+)?([A-Za-z_][A-Za-z_0-9]*=[^[:space:]]*[[:space:]]+)*'
re_lefthook0=${re_assign_pre}'LEFTHOOK='
re_guard_off=${re_assign_pre}'FLOWKIT_GIT_GUARD=off([[:space:]]|$)'

# Not a git command and no hook-bypass assignment -> silent pass. The git probe
# keeps the full command; the bypass-assignment probe uses the unquoted copy.
re_has_git='(^|[^[:alnum:]_./-])git([[:space:]]|$)'
if ! [[ "$CMD" =~ $re_has_git || "$CMD_NOQ" =~ $re_lefthook0 ]]; then
  exit 0
fi

# escape hatch: honored from the hook's env OR assigned on the command itself
if [[ "${FLOWKIT_GIT_GUARD:-}" == "off" || "$CMD_NOQ" =~ $re_guard_off ]]; then
  echo "[git-guard] FLOWKIT_GIT_GUARD=off -- destructive-git protection disabled for this command" >&2
  exit 0
fi

block() { # $1 = what matched, $2 = guidance
  {
    echo "[git-guard] blocked: $1"
    echo "Command: $CMD"
    echo "$2"
    echo "If a human explicitly approved this exact command, re-run it with FLOWKIT_GIT_GUARD=off."
  } >&2
  exit 2
}

# 'git' + optional global flags (-c k=v, -C dir, --flag[=v], -shorts) + subcommand
G='(^|[;&|[:space:]()])git([[:space:]]+(-[cC][[:space:]]+[^[:space:]]+|--[^[:space:]]+|-[[:alnum:]]+))*[[:space:]]+'

# ── our hook bypasses first: they defeat every other guard ─────────────────
[[ "$CMD_NOQ" =~ $re_lefthook0 ]] && block "LEFTHOOK= assignment (hook bypass)" \
  "Do not disable lefthook; let the hooks run and fix what they flag. A legitimate exception is made by the HOOK deciding on a condition it reads (a declared env flag it honors), never by bypassing it -- a skipped hook protects nothing."
re_no_verify=${G}'[^;&|]*--no-verify'
[[ "$CMD_NOQ" =~ $re_no_verify ]] && block "--no-verify (hook bypass)" \
  "Do not skip commit/push hooks; let them run and fix what they flag. If you genuinely need to proceed (e.g. legitimate index maintenance), make the hook DECIDE via a condition it reads -- an env flag it honors, or the '## preship config' hooks_skip -- don't bypass it. A bypassed hook protects nothing."

# core.hooksPath pointed elsewhere (or unset) silences every hook as surely as --no-verify
HP='[Cc][Oo][Rr][Ee]\.[Hh][Oo][Oo][Kk][Ss][Pp][Aa][Tt][Hh]'
re_hookspath_c='(^|[;&|[:space:]()])git[[:space:]]([^;&|]*[[:space:]])?-c[[:space:]]*'${HP}'='
re_hookspath_env=${re_assign_pre}'GIT_CONFIG_(PARAMETERS|COUNT|KEY_[0-9]+)=[^;&|]*'${HP}
[[ "$CMD_TOK" =~ $re_hookspath_c || "$CMD_TOK" =~ $re_hookspath_env ]] && block "git -c core.hooksPath=... (hook bypass)" \
  "Do not point hooks elsewhere for one command; let them run and fix what they flag."
re_hookspath_cfg=${G}'config[^;&|]*'${HP}'([[:space:]]+[^;&|[:space:]-]|[[:space:]]*=)'
re_hookspath_unset=${G}'config[^;&|]*(--unset(-all)?|[[:space:]]unset)[[:space:]]+'${HP}
[[ "$CMD_TOK" =~ $re_hookspath_cfg || "$CMD_TOK" =~ $re_hookspath_unset ]] && block "git config core.hooksPath (hook bypass)" \
  "Hook wiring is flowkit's job ('flowkit hooks'); reading it with 'git config core.hooksPath' is fine."

# -n is commit's short --no-verify (push -n is --dry-run, so commit only)
re_commit_n=${G}'commit([[:space:]]+[^;&|[:space:]]+)*[[:space:]]+-[[:alnum:]]*n[[:alnum:]]*([[:space:]]|$)'
[[ "$CMD_NOQ" =~ $re_commit_n ]] && block "git commit -n (short --no-verify, hook bypass)" \
  "Do not skip commit hooks: -n is --no-verify. Let them run and fix what they flag, or make the hook DECIDE via a condition it reads (the '## preship config' hooks_skip)."

# ── destructive git ────────────────────────────────────────────────────────
# --force-with-lease is the sanctioned alternative: strip it before probing
PROBE="${CMD//--force-with-lease/}"
re_force_push=${G}'push[^;&|]*[[:space:]](-[[:alnum:]]*f|--force)([[:space:]]|$)'
[[ "$PROBE" =~ $re_force_push ]] && block "git push --force" \
  "Use --force-with-lease if the remote truly needs rewriting."

# a leading + on a refspec forces that ref; ':branch' or --delete removes it on the remote
re_force_ref=${G}'push[^;&|]*[[:space:]]\+[^[:space:]]'
[[ "${CMD_TOK//--force-with-lease/}" =~ $re_force_ref ]] && block "git push +refspec (force push)" \
  "Use --force-with-lease if the remote truly needs rewriting."
re_push_delete=${G}'push[^;&|]*[[:space:]](:[^[:space:]]|-[[:alnum:]]*d[[:alnum:]]*([[:space:]]|$)|--delete([[:space:]]|$))'
[[ "$CMD_TOK" =~ $re_push_delete ]] && block "git push --delete / :branch (remote branch deletion)" \
  "Deleting a remote branch is the owner's call; ask, or let the PR merge delete it."

re_reset_hard=${G}'reset[^;&|]*--hard'
[[ "$CMD" =~ $re_reset_hard ]] && block "git reset --hard" \
  "Use 'git stash' or 'git restore' on specific paths instead of nuking the tree."

re_clean=${G}'clean[^;&|]*[[:space:]](-[[:alnum:]]*f[[:alnum:]]*|--force)([[:space:]]|$)'
[[ "$CMD" =~ $re_clean ]] && block "git clean -f" \
  "Untracked files would be deleted irreversibly. List them first with 'git clean -n'."

re_branch_D=${G}'branch[^;&|]*[[:space:]]-[[:alnum:]]*D[[:alnum:]]*([[:space:]]|$)'
# delete and force in the SAME branch command, either order
bd='(-[[:alnum:]]*d[[:alnum:]]*|--delete)' bf='(-[[:alnum:]]*f[[:alnum:]]*|--force)'
re_branch_df=${G}'branch([^;&|]*[[:space:]])?('${bd}'[[:space:]]([^;&|]*[[:space:]])?'${bf}'|'${bf}'[[:space:]]([^;&|]*[[:space:]])?'${bd}')([[:space:]]|$)'
[[ "$CMD" =~ $re_branch_D || "$CMD" =~ $re_branch_df ]] && block "git branch -D (or --delete --force)" \
  "Use 'git branch -d' so unmerged work is never dropped silently."

re_filter_branch=${G}'filter-branch([[:space:]]|$)'
[[ "$CMD" =~ $re_filter_branch ]] && block "git filter-branch" \
  "History rewriting is out of scope for agents; a human runs this deliberately."

re_stash_drop=${G}'stash[[:space:]]+(drop|clear)([[:space:]]|$)'
[[ "$CMD" =~ $re_stash_drop ]] && block "git stash drop/clear" \
  "Stashed work would be lost. Inspect it first with 'git stash list' / 'git stash show'."

re_checkout_dot=${G}'checkout[[:space:]]+(--[[:space:]]+)?\.([[:space:]]*$|[[:space:]]*[;&|])'
[[ "$CMD" =~ $re_checkout_dot ]] && block "git checkout -- . (whole tree discard)" \
  "Discard specific paths instead: 'git restore <file>'."

re_checkout_f=${G}'(checkout|switch)[^;&|]*[[:space:]](-[[:alnum:]]*f[[:alnum:]]*|--force|--discard-changes)([[:space:]]|$)'
[[ "$CMD" =~ $re_checkout_f ]] && block "git checkout/switch --force or --discard-changes" \
  "Local changes would be thrown away. Commit or stash them first."

re_restore_dot=${G}'restore([[:space:]]+-[^;&|[:space:]]+)*[[:space:]]+(--[[:space:]]+)?(\.|:/)([[:space:]]*$|[[:space:]]*[;&|])'
[[ "$CMD" =~ $re_restore_dot ]] && block "git restore . (whole tree discard)" \
  "Discard specific paths instead: 'git restore <file>'."

re_worktree_force=${G}'worktree[[:space:]]+remove[^;&|]*[[:space:]](-[[:alnum:]]*f[[:alnum:]]*|--force)([[:space:]]|$)'
[[ "$CMD" =~ $re_worktree_force ]] && block "git worktree remove --force" \
  "Uncommitted work in that worktree would be lost. Remove it without --force, or commit first."

re_update_ref=${G}'update-ref[[:space:]]+(-d|--delete)([[:space:]]|$)'
[[ "$CMD" =~ $re_update_ref ]] && block "git update-ref -d" \
  "Deleting refs by hand loses history anchors; a human runs this deliberately."

exit 0
