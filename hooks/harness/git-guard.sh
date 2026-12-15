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

# Cheap pre-filter on every Bash call: text with neither 'git' nor 'LEFTHOOK=' can
# never match below, and the heredoc/quote passes cost seconds on large commands.
[[ "$CMD" == *git* || "$CMD" == *LEFTHOOK=* || "$CMD" == *lefthook* ]] || exit 0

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

# One pass, quote to quote. CMD_NOQ (bypass-var probe): quoted spans dropped, each
# opening quote a space. CMD_TOK (flag/refspec probe): a quoted single token reads
# bare ("+main"), quoted text with spaces (a PR body) blanks, an empty '' reads "_".
tokenize() {
  local s="$1" noq="" tok="" pre q seg
  while [[ -n "$s" ]]; do
    pre="${s%%[\"\']*}"
    noq+="$pre" tok+="$pre"
    [[ "$pre" == "$s" ]] && break
    q="${s:${#pre}:1}" s="${s:${#pre}+1}" noq+=" "
    [[ "$s" == *"$q"* ]] || break
    seg="${s%%"$q"*}" s="${s#*"$q"}"
    if [[ -z "$seg" ]]; then tok+="_"; elif [[ "$seg" =~ [[:space:]] ]]; then tok+=" "; else tok+="$seg"; fi
  done
  printf -v CMD_NOQ '%s' "$noq"
  printf -v CMD_TOK '%s' "$tok"
}
tokenize "$CMD"

# Bypass vars count only in assignment position: command start, after env/export or
# other VAR=val words, or after do/then/else/{ (the escape hatch must work in loops).
re_assign_pre='(^|[;&|({]|[[:space:]](do|then|else)[[:space:]])[[:space:]]*((env|export)[[:space:]]+)?([A-Za-z_][A-Za-z_0-9]*=[^[:space:]]*[[:space:]]+)*'
re_lefthook0=${re_assign_pre}'LEFTHOOK='
re_guard_off=${re_assign_pre}'FLOWKIT_GIT_GUARD=off([[:space:]]|$)'

# Not a git command and no hook-bypass assignment -> silent pass. The git probe
# keeps the full command; the bypass-assignment probe uses the unquoted copy.
re_has_git='(^|[^[:alnum:]_./-])git([[:space:]]|$)'
re_lh_install='(^|[;&|[:space:]()])lefthook[[:space:]]+install([[:space:]]|$)'
lh_install=0
[[ "$CMD_TOK" =~ $re_lh_install ]] && lh_install=1
if ! [[ "$CMD" =~ $re_has_git || "$CMD_NOQ" =~ $re_lefthook0 || "$lh_install" == 1 ]]; then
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
# a force flag as its own word: -f, a short cluster holding f, or --force
F_FORCE='[[:space:]](-[[:alnum:]]*f[[:alnum:]]*|--force)([[:space:]]|$)'

# ── our hook bypasses first: they defeat every other guard ─────────────────
[[ "$CMD_NOQ" =~ $re_lefthook0 ]] && block "LEFTHOOK= assignment (hook bypass)" \
  "Do not disable lefthook; let the hooks run and fix what they flag. A legitimate exception is made by the HOOK deciding on a condition it reads (a declared env flag it honors), never by bypassing it -- a skipped hook protects nothing."
re_no_verify=${G}'[^;&|]*--no-verify'
[[ "$CMD_NOQ" =~ $re_no_verify ]] && block "--no-verify (hook bypass)" \
  "Do not skip commit/push hooks; let them run and fix what they flag. If you genuinely need to proceed (e.g. legitimate index maintenance), make the hook DECIDE via a condition it reads -- an env flag it honors, or the '## preship config' hooks_skip -- don't bypass it. A bypassed hook protects nothing."

# core.hooksPath pointed elsewhere (or unset) silences every hook as surely as --no-verify
HP='[Cc][Oo][Rr][Ee]\.[Hh][Oo][Oo][Kk][Ss][Pp][Aa][Tt][Hh]'
re_hookspath_c='('${G}'-c[[:space:]]*'${HP}'=|'${re_assign_pre}'GIT_CONFIG_(PARAMETERS|COUNT|KEY_[0-9]+)=[^;&|]*'${HP}')'
[[ "$CMD_TOK" =~ $re_hookspath_c ]] && block "git -c core.hooksPath=... (hook bypass)" \
  "Do not point hooks elsewhere for one command; let them run and fix what they flag."
re_hookspath_cfg=${G}'config[^;&|]*('${HP}'([[:space:]]+[^;&|[:space:]-]|[[:space:]]*=)|(--unset(-all)?|[[:space:]]unset)[[:space:]]+'${HP}')'
[[ "$CMD_TOK" =~ $re_hookspath_cfg ]] && block "git config core.hooksPath (hook bypass)" \
  "Hook wiring is flowkit's job ('flowkit hooks'); reading it with 'git config core.hooksPath' is fine."

# -n is commit's short --no-verify (push -n is --dry-run, so commit only)
re_commit_n=${G}'commit([[:space:]]+[^;&|[:space:]]+)*[[:space:]]+-[[:alnum:]]*n[[:alnum:]]*([[:space:]]|$)'
[[ "$CMD_NOQ" =~ $re_commit_n ]] && block "git commit -n (short --no-verify, hook bypass)" \
  "Do not skip commit hooks: -n is --no-verify. Let them run and fix what they flag, or make the hook DECIDE via a condition it reads (the '## preship config' hooks_skip)."

# ── destructive git ────────────────────────────────────────────────────────
# Every check reads one probe: quoted prose blanked (data, not commands) and
# --force-with-lease, the sanctioned alternative, stripped.
PROBE="${CMD_TOK//--force-with-lease/}"

re_force_push=${G}'push[^;&|]*'${F_FORCE}
[[ "$PROBE" =~ $re_force_push ]] && block "git push --force" \
  "Use --force-with-lease if the remote truly needs rewriting."

# a leading + on a refspec forces that ref; ':branch' or --delete removes it on the remote
re_force_ref=${G}'push[^;&|]*[[:space:]]\+[^[:space:]]'
[[ "$PROBE" =~ $re_force_ref ]] && block "git push +refspec (force push)" \
  "Use --force-with-lease if the remote truly needs rewriting."
re_push_delete=${G}'push[^;&|]*[[:space:]](:[^[:space:]]|-[[:alnum:]]*d[[:alnum:]]*([[:space:]]|$)|--delete([[:space:]]|$))'
[[ "$PROBE" =~ $re_push_delete ]] && block "git push --delete / :branch (remote branch deletion)" \
  "Deleting a remote branch is the owner's call; ask, or let the PR merge delete it."

re_reset_hard=${G}'reset[^;&|]*--hard'
[[ "$PROBE" =~ $re_reset_hard ]] && block "git reset --hard" \
  "Use 'git stash' or 'git restore' on specific paths instead of nuking the tree."

re_clean=${G}'clean[^;&|]*'${F_FORCE}
[[ "$PROBE" =~ $re_clean ]] && block "git clean -f" \
  "Untracked files would be deleted irreversibly. List them first with 'git clean -n'."

# delete+force in one branch command: a short cluster (-D, -df, -fd) or separate words
bd='(-[[:alnum:]]*d[[:alnum:]]*|--delete)' bf='(-[[:alnum:]]*f[[:alnum:]]*|--force)' sep='[[:space:]]([^;&|]*[[:space:]])?'
re_branch_D=${G}'branch'${sep}'(-[[:alnum:]]*(D|d[[:alnum:]]*f|f[[:alnum:]]*d)[[:alnum:]]*|'${bd}${sep}${bf}'|'${bf}${sep}${bd}')([[:space:]]|$)'
[[ "$PROBE" =~ $re_branch_D ]] && block "git branch -D (or --delete --force)" \
  "Use 'git branch -d' so unmerged work is never dropped silently."

re_filter_branch=${G}'filter-branch([[:space:]]|$)'
[[ "$PROBE" =~ $re_filter_branch ]] && block "git filter-branch" \
  "History rewriting is out of scope for agents; a human runs this deliberately."

re_stash_drop=${G}'stash[[:space:]]+(drop|clear)([[:space:]]|$)'
[[ "$PROBE" =~ $re_stash_drop ]] && block "git stash drop/clear" \
  "Stashed work would be lost. Inspect it first with 'git stash list' / 'git stash show'."

re_discard_dot=${G}'(checkout|restore)([[:space:]]+-[^;&|[:space:]]+)*[[:space:]]+(--[[:space:]]+)?(\.|:/)([[:space:]]*$|[[:space:]]*[;&|])'
[[ "$PROBE" =~ $re_discard_dot ]] && block "git checkout/restore . (whole tree discard)" \
  "Discard specific paths instead: 'git restore <file>'."

re_checkout_f=${G}'(checkout|switch)[^;&|]*([[:space:]]--discard-changes([[:space:]]|$)|'${F_FORCE}')'
[[ "$PROBE" =~ $re_checkout_f ]] && block "git checkout/switch --force or --discard-changes" \
  "Local changes would be thrown away. Commit or stash them first."

re_worktree_force=${G}'worktree[[:space:]]+remove[^;&|]*'${F_FORCE}
[[ "$PROBE" =~ $re_worktree_force ]] && block "git worktree remove --force" \
  "Uncommitted work in that worktree would be lost. Remove it without --force, or commit first."

re_update_ref=${G}'update-ref[[:space:]]+(-d|--delete)([[:space:]]|$)'
[[ "$PROBE" =~ $re_update_ref ]] && block "git update-ref -d" \
  "Deleting refs by hand loses history anchors; a human runs this deliberately."

# lefthook 2.x installs into a GLOBAL core.hooksPath unless the repo pins a local one,
# replacing the chain wrappers every repo relies on: ask the human, flowkit hooks pins first.
# Last, so a block above always wins over the ask
if [[ "$lh_install" == 1 ]] && [[ -n "$(git config --global core.hooksPath 2>/dev/null)" ]]; then
  if command -v jq >/dev/null 2>&1; then
    cwd="$(printf '%s' "$RAW" | jq -r '.cwd // empty' 2>/dev/null || true)"
  else
    cwd="$(printf '%s' "$RAW" | python3 -c 'import json,sys
try: print(json.load(sys.stdin).get("cwd") or "")
except Exception: pass' 2>/dev/null || true)"
  fi
  if [[ -z "$(git -C "${cwd:-$PWD}" config --local --get core.hooksPath 2>/dev/null)" ]]; then
    reason="lefthook install with a global core.hooksPath and no local pin writes its stubs over the global chain wrappers, and per-repo hooks stop running. Use 'flowkit hooks', which pins core.hooksPath to .git/hooks first."
    python3 -c 'import json,sys;print(json.dumps({"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":sys.argv[1]}}))' "$reason"
    exit 0
  fi
fi

exit 0
