# shellcheck shell=bash
# shellcheck disable=SC2154,SC2034,SC2153  # globals (TEAM, AGENT_ACTIONS, ...) live in install.sh/util.sh
# ── repo-wire: --repo mode -- wire centralized git hooks into target repos ──
# Sourced by scripts/install.sh (the entrypoint); never executed directly.

check_tool_versions() {
  local v missing=0
  if command -v lefthook >/dev/null 2>&1; then
    v="$(tool_version lefthook)"
    ver_ge "${v:-0}" "$MIN_LEFTHOOK" || { echo "x lefthook >= $MIN_LEFTHOOK required (found ${v:-?})"; missing=1; }
  else
    echo "x lefthook not found -- install it: brew install lefthook"; missing=1
  fi
  if command -v gitleaks >/dev/null 2>&1; then
    v="$(tool_version gitleaks)"
    ver_ge "${v:-0}" "$MIN_GITLEAKS" || { echo "x gitleaks >= $MIN_GITLEAKS required for 'gitleaks git' (found ${v:-?})"; missing=1; }
  else
    echo "x gitleaks not found -- install it: brew install gitleaks"; missing=1
  fi
  [[ "$missing" == 0 ]] || die "missing/outdated tools -- install them and re-run"
}

# The remote decides: a tag only in the local clone would pin a ref consumers
# cannot fetch. Loaded once per run (a workspace wires many repos).
load_hooks_tags() { # sets HOOKS_TAGS (newest first) and HOOKS_LATEST; local clone only offline
  # or with HOOKS_TAGS_LOCAL=1 (session notice: no network in the foreground)
  [[ -n "${HOOKS_TAGS_LOADED:-}" ]] && return 0
  local out
  if [[ -z "${HOOKS_TAGS_LOCAL:-}" ]] && out="$(git ls-remote --tags --refs --sort=-v:refname "$REMOTE_URL" 'hooks-v*' 2>/dev/null)"; then
    HOOKS_TAGS="$(printf '%s\n' "$out" | sed -n 's|.*refs/tags/||p')"
  else
    HOOKS_TAGS="$(git -C "$HOOKS_TAG_SRC" tag -l 'hooks-v*' --sort=-v:refname 2>/dev/null)"
  fi
  HOOKS_LATEST="$(printf '%s\n' "$HOOKS_TAGS" | head -1)"
  HOOKS_TAGS_LOADED=1
}

hooks_tag_exists() { # $1 = tag
  load_hooks_tags
  printf '%s\n' "$HOOKS_TAGS" | grep -qxF -- "$1"
}

pin_off_tag_list() { # $1 = pin; a hooks-v* tag the tag list does not know is never moved
  [[ "$1" == hooks-v* ]] && ! hooks_tag_exists "$1"
}

hooks_pin_state() { # $1 = config file; sets PIN_CUR and PIN_STATE (none|untagged|latest|off-list|behind)
  PIN_CUR="$(cfg_pinned_ref "$1")"
  if [[ -z "$PIN_CUR" ]]; then PIN_STATE=none; return 0; fi
  load_hooks_tags
  if [[ -z "$HOOKS_LATEST" ]]; then PIN_STATE=untagged
  elif [[ "$PIN_CUR" == "$HOOKS_LATEST" ]]; then PIN_STATE=latest
  elif pin_off_tag_list "$PIN_CUR"; then PIN_STATE=off-list
  else PIN_STATE=behind
  fi
}

# One definition of "our remotes item": git_url equal to $REMOTE_URL once a
# trailing / or .git is dropped on both sides.
FK_AWK_NORM='function norm(u) { sub(/\/+$/, "", u); sub(/\.git$/, "", u); sub(/\/+$/, "", u); return u }'

url_norm() { # $1 = git url without a trailing / or .git
  printf '%s\n' "$1" | awk "$FK_AWK_NORM"' { print norm($0) }'
}

remote_key() { url_norm "$REMOTE_URL"; } # a substring of any spelling of our remote

pinned_ref_awk() { # $1 = get|set, $2 = config file, $3 = new ref (set)
  awk -v mode="$1" -v url="$REMOTE_URL" -v ref="${3:-}" "$FK_AWK_NORM"'
    function val(s) { sub(/^[^:]*:[ \t]*/, "", s); sub(/[ \t]+#.*$/, "", s); sub(/[ \t]+$/, "", s); gsub(/["\047]/, "", s); return s }
    BEGIN { url = norm(url) }
    /^[^ \t#-]/ { if (inside && mode == "get") exit; inside = 0 }
    /^[ \t]*-?[ \t]*git_url:/ { if (inside && mode == "get") exit; inside = (norm(val($0)) == url); if (inside) found = 1 }
    inside && !done && /^[ \t]*ref:/ {
      done = 1
      if (mode == "get") { print val($0); exit }
      match($0, /^[ \t]*/); print substr($0, 1, RLENGTH) "ref: " ref; next
    }
    mode == "set" { print }
    END { if (mode == "get") { if (found && !done) print "(default)" } else exit done ? 0 : 1 }
  ' "$2"
}

# Prints the ref: of our remotes item, "(default)" when it has none, nothing
# when the file has no such item.
cfg_pinned_ref() { pinned_ref_awk get "$1"; }

set_pinned_ref() { # $1 = config file, $2 = new ref; rewrites only our item's ref: line
  local tmp
  tmp="$(mktemp)"
  pinned_ref_awk set "$1" "$2" > "$tmp" || { rm -f "$tmp"; return 1; }
  cat "$tmp" > "$1"; rm -f "$tmp"
}

write_remotes_config() { # $1 = destination yml path
  local ref
  load_hooks_tags
  ref="${HOOKS_LATEST:-main}"
  cat > "$1" <<EOF
# Managed by dPeluChe/skills scripts/install.sh --repo.
# ref is a hooks-v* tag so a merge reaches no repo until promoted: docs/GUIDES/HOOKS.md there.
remotes:
  - git_url: $REMOTE_URL
    ref: $ref
    refetch_frequency: 24h
    configs:
      - hooks/lefthook-base.yml
EOF
  note "-> wrote $(basename "$1") (hooks pinned to $ref)"
  [[ "$ref" == main ]] && note "-> no hooks-v* tag published yet: pinned to main until one exists (then: flowkit upgrade --repin)"
  return 0
}

chain_husky() { # $1 = target repo; append lefthook to husky hooks, never replace
  local target="$1" hook file
  note "-> husky detected -- chaining lefthook after it (not replacing)"
  for hook in pre-commit pre-push; do
    file="$target/.husky/$hook"
    if [[ -f "$file" ]] && grep -q "lefthook run $hook" "$file"; then
      continue
    fi
    printf 'lefthook run %s "$@"\n' "$hook" >> "$file"
    chmod +x "$file"
    note "-> chained lefthook into .husky/$hook"
  done
  echo "  NOTE: hooks stay husky-managed; lefthook runs as the last step of each."
}

warn_displaced_hooks() { # $1 = target. `lefthook install` backs a pre-existing .git/hooks/<hook> up to <hook>.old and never runs it.
  # flowkit surfaces it instead of chaining: chaining makes the old hook's exit code
  # final, so an `exit 0` hook would mask a blocked secret. See docs/ARCHITECTURE/FLOWKIT_INTERNALS.md
  local target="$1" gitdir hk old found=""
  gitdir="$(git -C "$target" rev-parse --absolute-git-dir 2>/dev/null)" || return 0
  for hk in $FK_HOOKS; do
    old="$gitdir/hooks/$hk.old"
    [[ -f "$old" ]] && found="$found $hk"
  done
  if [[ -n "$found" ]]; then
    note "!! pre-existing hook(s) displaced by lefthook:${found} -- backed up to .git/hooks/<hook>.old but NOT run"
    note "   migrate the logic into lefthook.yml / the '## preship config', or record a conscious skip. Auto-chaining is unsafe (an old hook's exit 0 would mask a blocked secret)."
    agent_action "Pre-existing git hook(s) displaced by lefthook (${found# }): each is backed up at .git/hooks/<hook>.old but no longer runs. Migrate its logic into lefthook.yml or the '## preship config', then delete the .old. flowkit does NOT auto-chain it -- an old hook exiting 0 would mask a lefthook secret-block. flowkit hooks --verify FAILs until resolved."
  fi
}

# Global core.hooksPath is NOT a blocker when it holds CHAIN wrappers -- files
# that delegate to $(git rev-parse --git-dir)/hooks/<hook> when it exists, so
# locally installed lefthook hooks still run through the chain.
FK_HOOKS="pre-commit pre-push commit-msg"

global_hooks_dir() { # the global core.hooksPath, ~ expanded; fails when unset
  local gp
  gp="$(git config --global core.hooksPath 2>/dev/null)" && [[ -n "$gp" ]] || return 1
  echo "${gp/#\~/$HOME}"
}

chain_wrapper_body() { # $1 = hook name; the 'git rev-parse --git-dir' text is what the status reads
  local body
  printf '%s\n' '#!/bin/sh' \
    '# Chain wrapper (flowkit): a global core.hooksPath disables per-repo hooks, so delegate.' \
    "# The repo's own hook first, else lefthook when the repo has a config. Runs on every git operation: few forks."
  if [[ "$1" == commit-msg ]]; then
    [[ -f "$FK_LIB_DIR/attribution.sh" ]] || { echo "chain_wrapper_body: $FK_LIB_DIR/attribution.sh missing" >&2; return 1; }
    grep -v '^[[:space:]]*#' "$FK_LIB_DIR/attribution.sh"
    # shellcheck disable=SC2016  # the wrapper expands $1 at hook time
    printf '%s\n' 'fk_strip_attribution "$1"'
  fi
  IFS= read -r -d '' body <<'BODY' || true
nl='
'
gd="$(git rev-parse --git-dir --git-common-dir)"
for d in "${gd%%"$nl"*}" "${gd#*"$nl"}"; do
  [ -x "$d/hooks/@HOOK@" ] && exec "$d/hooks/@HOOK@" "$@"
done
for c in lefthook lefthook-local .lefthook .config/lefthook; do
  for e in yml yaml json toml; do
    [ -f "./$c.$e" ] || continue
    PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
    command -v lefthook >/dev/null 2>&1 || { echo "flowkit: lefthook not found, @HOOK@ hooks skipped" >&2; exit 0; }
    exec lefthook run @HOOK@ "$@"
  done
done
exit 0
BODY
  printf '%s' "${body//@HOOK@/$1}"
}

stale_wrappers() { # flowkit-written global wrappers whose body is not today's; prints hook names
  local gp hook file
  gp="$(global_hooks_dir)" || return 0
  for hook in $FK_HOOKS; do
    file="$gp/$hook"
    { [[ -f "$file" ]] && grep -q '^# Chain wrapper' "$file"; } || continue
    [[ "$(cat "$file")" == "$(chain_wrapper_body "$hook")" ]] || printf '%s ' "$hook"
  done
}

wrappers_broken_msg() { # $1 = broken hooks
  echo "global core.hooksPath: chain wrapper(s) replaced or missing for: $1 -- a repo with its own .git/hooks may not run them; run: flowkit hooks --restore-wrappers"
}

global_hookspath_status() { # prints: none | chained | broken:<missing hooks>
  local gp missing="" hook file body
  gp="$(global_hooks_dir)" || { echo "none"; return 0; }
  for hook in $FK_HOOKS; do
    file="$gp/$hook"
    # commit-msg is optional, but a lefthook stub there is the same clobbering
    [[ "$hook" == commit-msg && ! -e "$file" ]] && continue
    # read, not grep: this runs on every session start
    # git skips a non-executable hook, so it is no wrapper
    body=""; [[ -f "$file" && -x "$file" ]] && { IFS= read -r -d '' body < "$file" || true; }
    [[ "$body" == *'git rev-parse --git-dir'* ]] || missing="$missing $hook"
  done
  if [[ -z "$missing" ]]; then echo "chained"; else echo "broken:${missing# }"; fi
}

local_tracked_hookspath() { # $1 = target repo; prints the repo-relative LOCAL
  # core.hooksPath dir when it is TRACKED (versioned hooks like .githooks);
  # fails otherwise. Installing lefthook stubs there would modify tracked files.
  local target="$1" lp
  lp="$(git -C "$target" config --local core.hooksPath 2>/dev/null || true)"
  [[ -n "$lp" ]] || return 1
  lp="${lp/#\~/$HOME}"
  case "$lp" in
    "$target"/*) lp="${lp#"$target"/}" ;;
    /*) return 1 ;;   # absolute path outside the repo: nothing tracked to protect
  esac
  [[ -n "$(git -C "$target" ls-files -- "$lp" 2>/dev/null)" ]] || return 1
  printf '%s\n' "$lp"
}

verify_tracked_hooks_dir_clean() { # $1 = target repo, $2 = tracked hooks dir
  # (repo-relative). Undo anything lefthook wrote into it: restore modified
  # tracked files, delete untracked stubs -- only files that mention lefthook.
  local target="$1" dir="$2" dirty line st path
  dirty="$(git -C "$target" status --porcelain -- "$dir" 2>/dev/null || true)"
  if [[ -z "$dirty" ]]; then
    note "-> tracked hooks dir $dir verified clean (git status)"
    return 0
  fi
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    st="${line:0:2}"; path="${line:3}"
    grep -q lefthook "$target/$path" 2>/dev/null || continue
    if [[ "$st" == "??" ]]; then
      rm -f "$target/$path"; note "-> removed lefthook stub $path from tracked hooks dir"
    else
      git -C "$target" checkout -- "$path" 2>/dev/null \
        && note "-> restored $path (lefthook had overwritten it)"
    fi
  done <<<"$dirty"
  dirty="$(git -C "$target" status --porcelain -- "$dir" 2>/dev/null || true)"
  if [[ -z "$dirty" ]]; then
    note "-> tracked hooks dir $dir verified clean (git status)"
  else
    bad "tracked hooks dir $dir still has changes after install -- review: git -C $target status -- $dir"
  fi
}

remotes_snippet() { # the remotes block to merge by hand
  echo "  remotes:"
  echo "    - git_url: $REMOTE_URL"
  load_hooks_tags
  echo "      ref: ${HOOKS_LATEST:-main}"
  echo "      refetch_frequency: 24h"
  echo "      configs: [hooks/lefthook-base.yml]"
}

install_stubs() { # $1 = target repo; lefthook stubs where git runs them, never in a global hooksPath
  local target="$1" hookspath gitdir local_hp
  hookspath="$(global_hookspath_status)"
  if [[ -d "$target/.husky" ]]; then
    chain_husky "$target"
  elif local_hp="$(local_tracked_hookspath "$target")"; then
    # repo-LOCAL core.hooksPath pointing at a TRACKED dir (versioned hooks):
    # never install stubs there -- lefthook would rewrite tracked files. Same
    # scoped override as the global-chained case: stubs go to .git/hooks.
    gitdir="$(git -C "$target" rev-parse --absolute-git-dir)"
    if ( cd "$target" && GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath \
        GIT_CONFIG_VALUE_0="$gitdir/hooks" lefthook install --force ); then
      note "-> local core.hooksPath ($local_hp) is tracked -- lefthook stubs installed in .git/hooks; the project's hooks in $local_hp stay intact"
    else
      bad "lefthook install --force failed -- see its message above; fix and re-run"
    fi
    verify_tracked_hooks_dir_clean "$target" "$local_hp"
    # honesty check: with a LOCAL core.hooksPath git only ever runs $local_hp --
    # the stubs in .git/hooks are dead code unless the project's hooks delegate
    local delegated=1 h
    for h in pre-commit pre-push; do
      hook_invokes_lefthook "$target" "$h" || delegated=0
    done
    if [[ "$delegated" == 0 ]]; then
      note "!! hooks NOT active in this repo: git uses the tracked hooksPath ($local_hp), so the lefthook stubs in .git/hooks are never invoked"
      note "   two ways out:"
      note "   1) PR a delegation line into the project's own hooks -- append to $local_hp/pre-commit and $local_hp/pre-push (matching hook name):"
      note '        command -v lefthook >/dev/null 2>&1 && lefthook run pre-commit "$@"'
      note "   2) skip consciously: this repo keeps only its own hooks (re-check any time with: flowkit hooks --verify)"
      agent_action "Hooks NOT active in this repo (tracked core.hooksPath $local_hp). Either PR the lefthook delegation line into $local_hp/pre-commit and $local_hp/pre-push, or record the conscious skip."
    fi
  elif [[ "$hookspath" == broken:* ]]; then
    bad "$(wrappers_broken_msg "${hookspath#broken:}"), then re-run flowkit hooks"
  elif [[ "$hookspath" == "chained" ]]; then
    # lefthook 2.x installs into a GLOBAL core.hooksPath and clobbers the chain;
    # a LOCAL pin wins over global, so stubs and checksum stay in .git/hooks
    gitdir="$(git -C "$target" rev-parse --absolute-git-dir)"
    # say it out loud when an already-wired repo is being brought up to the
    # current convention: this is the moment the recurring warning stops, and
    # `flowkit hooks` is the entry point everyone already runs
    local moved
    if moved="$(hookspath_moved "$target")"; then
      note "-> moved repo: local core.hooksPath pointed at $moved; re-pinning to this repo's .git/hooks"
    elif [[ -z "$(git -C "$target" config --local --get core.hooksPath 2>/dev/null)" ]]; then
      note "-> wired before the local pin existed: pinning now (this is what stops the repeated lefthook sync warning)"
    fi
    git -C "$target" config core.hooksPath "$gitdir/hooks"
    if ( cd "$target" && lefthook install --force ); then
      note "-> global hooksPath: local core.hooksPath pinned to .git/hooks; chain wrappers untouched"
    else
      bad "lefthook install --force failed -- see its message above; fix and re-run"
    fi
  elif ( cd "$target" && lefthook install ); then
    note "-> lefthook install done"
  else
    bad "lefthook install failed -- see its message above (e.g. a custom core.hooksPath); fix and re-run"
  fi
}


personal_cfg_hook() { # the post-checkout body; git runs it at the end of `git worktree add`
  cat <<'EOF'
#!/bin/sh
# flowkit: lefthook.yml is personal here (ignored), so git never brings it to a new worktree. Link it.
[ -f .git ] || exit 0  # the main checkout: nothing to link
top="$(git rev-parse --show-toplevel)" || exit 0
main="$(git rev-parse --path-format=absolute --git-common-dir)" || exit 0
main="${main%/.git}"
for f in lefthook.yml lefthook-local.yml; do
  [ -f "$main/$f" ] && [ ! -e "$top/$f" ] && git check-ignore -q "$top/$f" && ln -s "$main/$f" "$top/$f" 2>/dev/null
done
exit 0
EOF
}

share_personal_cfg() { # $1 = target; with an ignored lefthook.yml, worktrees ran no hooks at all
  local own hook wt body
  git -C "$1" check-ignore -q lefthook.yml 2>/dev/null || return 0
  own="$(own_hooks_dir "$1")"; hook="$own/post-checkout"; body="$(personal_cfg_hook)"
  while IFS= read -r wt; do
    [[ ! -d "$wt" ]] || ( cd "$wt" && sh -c "$body" )
  done < <(repo_worktrees "$1")
  if [[ -e "$hook" ]] && ! grep -q '^# flowkit: lefthook.yml is personal' "$hook"; then
    note "! .git/hooks/post-checkout is not flowkit's: a new worktree gets no lefthook.yml until you re-run flowkit hooks"
  elif [[ "$(effective_hooks_dir "$1")" != "$own" ]]; then
    note "! git runs another hooks folder here: a new worktree gets no lefthook.yml until you re-run flowkit hooks"
  else
    printf '%s\n' "$body" > "$hook"; chmod +x "$hook"
    note "-> new worktrees get a link to the personal lefthook.yml (post-checkout)"
  fi
}

wire_repo_hooks() { # $1 = target repo (absolute); full wiring of ONE repo, no exit
  local target="$1" team="$TEAM" cfg_file answer had_lefthook_yml=0
  AGENT_ACTIONS=""
  [[ -f "$target/lefthook.yml" ]] && had_lefthook_yml=1

  # solo vs team: flag wins; otherwise ask (non-interactive defaults to solo)
  if [[ "$team" == 0 && -t 0 ]]; then
    read -r -p "Does $(basename "$target") have a team (shared lefthook.yml)? [y/N] " answer
    [[ "$answer" == [yY]* ]] && team=1
  fi

  # lefthook 2.x merges remotes only from lefthook.yml, never from lefthook-local.yml:
  # team mode keeps lefthook.yml personal (.git/info/exclude) unless the team tracks one
  cfg_file="$target/lefthook.yml"
  if [[ -f "$cfg_file" ]] && grep -qF "$(remote_key)" "$cfg_file"; then
    # already wired: keep the file, it may hold the repo's own migrated jobs
    note "-> lefthook.yml already references the central hooks -- left as is"
    # report only: these locals shadow the upgrade globals for this one call
    local REPIN=0 UPGRADE_PENDING=0 f
    for f in $(lefthook_cfg_files "$target"); do report_hooks_pin "$target" "$f"; done
  elif [[ -f "$cfg_file" ]] && { git -C "$target" ls-files --error-unmatch lefthook.yml >/dev/null 2>&1 \
       || grep -Eqv '^[[:space:]]*(#|$)' "$cfg_file"; }; then
    if [[ "$team" == 1 ]] && git -C "$target" ls-files --error-unmatch lefthook.yml >/dev/null 2>&1; then
      bad "the team's tracked lefthook.yml has no remotes block, and lefthook 2.x ignores remotes in lefthook-local.yml: add this block to lefthook.yml through the repo's own flow (a PR), then re-run flowkit hooks --team:"
      remotes_snippet
      return 0  # nothing else is written: a half-wired team repo would look done
    fi
    bad "lefthook.yml exists and does not reference $REMOTE_URL -- merge this snippet manually:"
    remotes_snippet
  else
    # absent, or only comments (the sample 'lefthook install' writes): nothing to keep
    write_remotes_config "$cfg_file"
    if [[ "$team" == 1 ]]; then
      exclude_add "$target" "lefthook.yml"
      note "-> team mode: lefthook.yml is personal (.git/info/exclude); lefthook 2.x reads remotes only from lefthook.yml"
    fi
  fi
  if [[ "$team" == 1 ]] && grep -qF "$(remote_key)" "$target/lefthook-local.yml" 2>/dev/null; then
    note "-> lefthook-local.yml still names the central remote; lefthook ignores remotes there, safe to delete that block"
  fi

  install_stubs "$target"
  share_personal_cfg "$target"
  warn_displaced_hooks "$target"   # never silently drop a repo's own pre-existing hook

  run_gitleaks_baseline "$target" "$team"
  # a repo-local gitleaks rule is the project's false-positive call, never stamped;
  # the nudge prints only on the first wiring
  if [[ "$had_lefthook_yml" == 0 && ! -f "$target/.gitleaks.toml" ]]; then
    agent_action "Secret scanning uses the central rules (dpat_/GitHub-PAT/AWS/Sentry/Postgres/ITERIS + docs allowlist). ONLY if this repo mints its OWN token format that none of those cover, add a repo-local .gitleaks.toml with just that rule: it runs IN ADDITION to the central config (never instead), so it cannot lower coverage. If the repo only consumes standard tokens (JWT, BYO keys), do NOT add one -- central already covers it."
  fi
  ensure_flow_import "$target" "$team"
  ensure_ship_config_template "$target"
  ensure_steward_skill "$target"
  check_agent_docs_fences "$target"
  if docs_is_published_site "$target"; then
    # agent guidance travels attached to the fence finding itself (see
    # check_agent_docs_fences) -- a second standalone line duplicated it
    note "-> docs/ looks like a PUBLISHED SITE (CNAME/index.html/_config.yml or a Pages workflow)"
  fi
  # the install ENDS with the effective-state verification -- no false "wired ok"
  LAST_VERIFY_RC=0
  verify_repo_hooks "$target" || LAST_VERIFY_RC=1
  if [[ "$LAST_VERIFY_RC" -ne 0 ]]; then
    VERIFY_FAILED=$((VERIFY_FAILED + 1))
    agent_action "flowkit hooks --verify FAILED for this repo -- hooks are not fully active; see the verify lines above (delegation PR or conscious skip)."
  fi
  print_agent_actions
}

is_repo_root() { # $1 = dir; a stray .git/ (say, only hooks/) resolves to the parent repo: not one
  [[ -e "$1/.git" && "$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" == "$(cd "$1" && pwd -P)" ]]
}

list_child_repos() { # $1 = candidate workspace root; prints 1st-level dirs that are git repos
  local d
  for d in "$1"/*/; do
    is_repo_root "${d%/}" && printf '%s\n' "${d%/}"
  done
  return 0
}

verify_workspace_root() { # $1 = root with a lock-root job and no central hooks: the lock, then each sub-repo
  local target="$1" child rc=0 st
  st="$(lock_root_state "$target")"
  if [[ "$st" == active ]]; then echo "ok lock-root: a commit at the root needs WORKSPACE_INDEX=1"
  else echo "x lock-root: job present, but git runs no pre-commit stub for it; run: flowkit hooks --lock-root"; rc=1; fi
  while IFS= read -r child; do
    echo ""; verify_repo_hooks "$child" || rc=1
  done < <(list_child_repos "$target")
  return "$rc"
}

wire_root_lock() { # $1 = workspace root; only the stub its lock-root job needs, no central hooks
  local target="$1" st
  if [[ "$(lock_root_state "$target")" == active ]]; then note "-> lock-root already active at the root"; return 0; fi
  note "-- lock-root: installing the root's own pre-commit stub (no central hooks at a root)"
  install_stubs "$target"
  st="$(lock_root_state "$target")"
  if [[ "$st" == active ]]; then note "-> lock-root active: a commit at the root now needs WORKSPACE_INDEX=1"
  else bad "lock-root still $st at $target -- see the lines above"; fi
}

install_repo() {
  local target child before name
  target="$(cd "$TARGET_REPO" 2>/dev/null && pwd)" || die "not a directory: $TARGET_REPO"
  git -C "$target" rev-parse --git-dir >/dev/null 2>&1 || die "not a git repo: $target"

  # --verify: effective-state check only, no wiring, exit 0/1
  if [[ "$VERIFY_ONLY" == 1 ]]; then
    if lock_root_job "$target" && [[ -z "$(lefthook_cfg_files "$target")" ]]; then verify_workspace_root "$target"; exit $?; fi
    if verify_repo_hooks "$target"; then exit 0; else exit 1; fi
  fi

  check_tool_versions

  local kids children=()
  kids="$(list_child_repos "$target")"
  # an empty workspace root has no clones yet: the lock is all it takes, never the central hooks
  if [[ "$LOCK_ROOT" == 1 ]] || ws_root_empty "$target" "$kids"; then
    lock_root_job "$target" \
      || die "no lock-root job in $target/lefthook.yml: a workspace root takes only its lock; run flowkit workspace init <name>, or add the job flowkit workspace-health names"
    wire_root_lock "$target"
    if [[ "$PROBLEMS" -gt 0 ]]; then problem_summary; exit 1; fi
    exit 0
  fi

  while IFS= read -r child; do [[ -z "$child" ]] || children+=("$child"); done <<< "$kids"

  # plain repo (no git children) → wire it directly, previous behavior
  if [[ "${#children[@]}" -eq 0 ]]; then
    wire_repo_hooks "$target"
    if [[ "$PROBLEMS" -gt 0 ]]; then
      problem_summary
      exit 1
    fi
    if [[ "$VERIFY_FAILED" -gt 0 ]]; then
      echo "-- wiring finished, but hooks are NOT fully active in $target -- see the verify report above."
    else
      echo "-- hooks wired into $target. First commit exercises them."
    fi
    exit 0
  fi

  # WORKSPACE: a git repo whose 1st-level children are git repos themselves.
  # Each child gets wired; the parent is skipped by default (workspace roots
  # carry their own no-commit locks) unless --include-parent.
  note "-> workspace detected: ${#children[@]} child repo(s) under $target"
  local targets=() results=()
  if [[ "$INCLUDE_PARENT" == 1 ]]; then
    targets+=("$target")
  else
    note "-> parent skipped (use --include-parent to wire it too)"
    if lock_root_job "$target"; then
      before="$PROBLEMS"; wire_root_lock "$target"
      if [[ "$PROBLEMS" -gt "$before" ]]; then results+=("(root lock-root)|lock-root not active")
      else results+=("(root lock-root)|ok"); fi
    fi
  fi
  targets+=("${children[@]}")

  for child in "${targets[@]}"; do
    name="$(basename "$child")"
    [[ "$child" == "$target" ]] && name="$name (parent)"
    before="$PROBLEMS"
    echo ""
    note "-- wiring $name"
    wire_repo_hooks "$child"
    if [[ "$PROBLEMS" -gt "$before" ]]; then
      results+=("$name|$((PROBLEMS - before)) problem(s)")
    elif [[ "$LAST_VERIFY_RC" -ne 0 ]]; then
      results+=("$name|hooks NOT active (verify failed)")
    else
      results+=("$name|ok")
    fi
  done

  echo ""
  echo "-- workspace report ($target)"
  printf '  %-32s %s\n' "repo" "result"
  printf '  %-32s %s\n' "----" "------"
  for child in "${results[@]}"; do
    printf '  %-32s %s\n' "${child%%|*}" "${child##*|}"
  done
  if [[ "$PROBLEMS" -gt 0 ]]; then
    problem_summary
    exit 1
  fi
  if [[ "$VERIFY_FAILED" -gt 0 ]]; then
    echo "-- wired ${#targets[@]} repo(s); hooks NOT fully active in $VERIFY_FAILED of them -- see the verify lines above."
  else
    echo "-- hooks wired into ${#targets[@]} repo(s). First commit in each exercises them."
  fi
  exit 0
}

# hooks-v0.4.3 renamed the pre-push job: a local override still naming the old one becomes a
# second job with no run/script, and lefthook then fails every push
old_job_files() { # $1 = repo root -> lefthook configs (any of them, local ones too) naming it
  local f out=""
  for f in lefthook.yml lefthook.yaml .lefthook.yml .lefthook.yaml lefthook-local.yml lefthook-local.yaml .lefthook-local.yml .lefthook-local.yaml; do
    grep -qE '^[[:space:]]*-?[[:space:]]*name:[[:space:]]*["'"'"']?ship-config-gate["'"'"']?[[:space:]]*(#.*)?$' "$1/$f" 2>/dev/null \
      && out="${out:+$out }$f"
  done
  printf '%s' "$out"
}
