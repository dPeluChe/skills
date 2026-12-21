# shellcheck shell=bash
# shellcheck disable=SC2154  # globals (REPO_DIR, REMOTE_URL via util, ...) come from install.sh
# ── verify: effective hook state -- merged jobs, canary probe, full report ──
# Sourced by scripts/install.sh (the entrypoint); never executed directly.

lefthook_jobs_count() { # $1 = target repo, $2 = hook; how many jobs/commands the
  # MERGED config (lefthook dump: local + remotes cache) resolves for that hook.
  # Prints 0 when the config is inert or unparseable -- that IS the finding.
  ( cd "$1" && lefthook dump -f json 2>/dev/null ) | python3 -c '
import json, sys
try:
    cfg = json.load(sys.stdin)
except Exception:
    print(0)
    raise SystemExit
hook = cfg.get(sys.argv[1]) or {}
print(len(hook.get("jobs") or []) + len(hook.get("commands") or {}))
' "$2" 2>/dev/null || echo 0
}

lefthook_hook_types() { # $1 = target repo; git hooks the MERGED config declares, one per line
  ( cd "$1" && lefthook dump -f json 2>/dev/null ) | python3 -c '
import json, sys
try:
    cfg = json.load(sys.stdin)
except Exception:
    raise SystemExit
for k, v in cfg.items():
    if isinstance(v, dict) and (v.get("jobs") or v.get("commands") or v.get("scripts")):
        print(k)
' 2>/dev/null
}

gitleaks_allowlist_paths() { # $1 = target; prints the path patterns the central pass never scans.
  # The allowlist is by FILE TYPE, not by whether a value is an example: a real key
  # in an allowlisted path commits clean, so verify says it out loud.
  local cfg
  cfg="$(fk_gitleaks_central)"
  [[ -n "$cfg" && -f "$cfg" ]] || return 0
  awk '/^\[allowlist\]/{f=1} f && /^paths[[:space:]]*=/{p=1; next} p && /^\]/{exit} p{print}' "$cfg" 2>/dev/null \
    | tr -d "'" | sed 's/^[[:space:]]*//; s/,[[:space:]]*$//' \
    | grep -vE '^[[:space:]]*$|lock' | tr '\n' ' '
}

canary_panel() { # prints "label<TAB>line-content": one shape per central custom rule + one default-ruleset shape.
  # Values are assembled from fragments (no secret-shaped literal in this repo) and
  # deterministic (random draws hit gitleaks stopwords): docs/FEATURES/CANARY_DETERMINISM.md.
  # Panel design and the unshaped github-pat rule: docs/ARCHITECTURE/FLOWKIT_INTERNALS.md
  local hex64 hex32 akia strp iter24 pgpw
  hex64="$(printf '0123456789abcdef%.0s' 1 2 3 4)"
  hex32="$(printf '0123456789abcdef%.0s' 1 2)"
  akia="$(printf 'AKIA%s' '2J94QXKZR7T3W8Y5')"
  # strict-format DEFAULT rule (stripe-access-token): no entropy or stopword
  # heuristic, so it is caught whenever useDefault is on and missed the moment
  # it is turned off, which is the regression this shape exists to catch
  strp='sk_''live_''4eC39HqLyjWDarjtT1zdp7dc'
  iter24="$(printf 'Kq7Xm2Vt%.0s' 1 2 3)"
  pgpw="$(printf 'Rn5Wd8Jb%.0s' 1 2)"
  printf 'dpat\ttoken = "dpat_%s"\n' "$hex64"
  printf 'aws\tkey = "%s"\n' "$akia"
  printf 'postgres-uri\turl = "%s%s:%s%s"\n' 'postgres''ql://' 'svcuser' "$pgpw" '@db.prod.internal/appdb'
  printf 'sentry-dsn\tdsn = "https://%s@o987654.ingest.sentry.io/7654321"\n' "$hex32"
  printf 'iteris-token\tITERIS_SYNC_TOKEN=sync_%s\n' "$iter24"
  printf 'default-ruleset\tkey = "%s"\n' "$strp"
}

canary_sweep() { # $1 = target, $2 = git dir, $3 = own pid: drop dead runs' temp indexes and,
  # when no other verify is mid-probe here, any UNTRACKED canary file left in the work tree
  local f pid live=0
  for f in "$2"/flowkit-canary-index.*; do
    [[ -e "$f" ]] || continue
    pid="${f%.lock}"; pid="${pid##*.}"
    [[ "$pid" =~ ^[0-9]+$ ]] || continue
    if [[ "$pid" != "$3" ]] && kill -0 "$pid" 2>/dev/null; then live=1; else rm -f "$f"; fi
  done
  (( live )) && return 0
  for f in "$1"/flowkit-canary-*.txt; do
    [[ -f "$f" ]] || continue
    git -C "$1" ls-files --error-unmatch -- "${f##*/}" >/dev/null 2>&1 || rm -f "$f"
  done
}

canary_stage() { # $1 = target, $2 = temp index, $3 = path, $4 = blob: HEAD (or empty) plus that one file
  rm -f "$2"
  ( cd "$1" && { GIT_INDEX_FILE="$2" git read-tree HEAD 2>/dev/null || GIT_INDEX_FILE="$2" git read-tree --empty; } \
    && GIT_INDEX_FILE="$2" git update-index --add --cacheinfo "100644,$4,$3" ) >/dev/null 2>&1
}

canary_secret_scan() { # $1 = target repo. Efficacy probe of the EFFECTIVE gate, per shape.
  # Returns 0 all blocked, 1 a shape UNSEEN, 2 probe failed, 3 no pre-commit hook,
  # 4 no HEAD yet (deferred, not a failure). Why a panel: docs/ARCHITECTURE/FLOWKIT_INTERNALS.md
  CANARY_REPORT=""; CANARY_UNSEEN=""
  git -C "$1" rev-parse HEAD >/dev/null 2>&1 || return 4
  canary_guarded "$1" canary_probe
}

canary_guarded() { # $1 = target, $2 = probe fn run as "$2 target gitdir"; its code, 2 with no git dir
  local target="$1" gitdir rc=0 done_cmd prev_int prev_term
  gitdir="$(git -C "$target" rev-parse --absolute-git-dir)" || return 2
  # a killed verify (SIGKILL, or a hook that died on its closed pipe) can leave the temp
  # index and a secret-shaped canary file in the work tree: sweep before, after and on a signal
  done_cmd="canary_sweep $(printf '%q' "$target") $(printf '%q' "$gitdir") $$"
  eval "$done_cmd"
  prev_int="$(trap -p INT)"; prev_term="$(trap -p TERM)"
  # shellcheck disable=SC2064  # expand now: fixed paths, not what $target means at signal time
  trap "$done_cmd; exit 130" INT
  # shellcheck disable=SC2064
  trap "$done_cmd; exit 143" TERM
  "$2" "$target" "$gitdir" || rc=$?
  eval "$done_cmd"
  trap - INT TERM
  eval "${prev_int:-}"; eval "${prev_term:-}"
  return "$rc"
}

canary_probe() { # $1 = target, $2 = git dir. Each shape is staged in its own temp index and
  # judged by the hook git really runs; returns canary_secret_scan's codes 0 to 3
  local target="$1" gitdir="$2" tmpidx blob out hookfile label content
  local -a unseen=()
  hookfile="$(effective_hooks_dir "$target")/pre-commit"
  [[ -x "$hookfile" ]] || return 3
  tmpidx="$gitdir/flowkit-canary-index.$$"
  # the verdict is the secret job's; skipping the advisory jobs saves ~60ms a run
  # lock-root rejects every commit at a workspace root by design; the secret jobs are the verdict
  local LEFTHOOK_EXCLUDE="block-env-files,loc-warning,lint-health-staged,lockfile-canary-nudge,default-branch-nudge,lock-root"
  export LEFTHOOK_EXCLUDE

  stage_one() { # $1 = filename, $2 = line content -> fresh isolated temp index
    blob="$(printf '%s\n' "$2" | git -C "$target" hash-object -w --stdin)" || return 1
    canary_stage "$target" "$tmpidx" "$1" "$blob"
  }

  # warm-up first: the first run fetches the remotes cache and can block once even
  # when the steady-state merge is empty; the steady-state verdict is what counts
  if ! stage_one "flowkit-canary-warmup.txt" '# flowkit canary warm-up (no secret)'; then
    return 2
  fi
  ( cd "$target" && GIT_INDEX_FILE="$tmpidx" "$hookfile" ) >/dev/null 2>&1 || true

  # head -n N closes the pipe and the next printf in canary_panel dies with
  # SIGPIPE, which the wiring stderr check treats as a shell error.
  # FLOWKIT_CANARY_SHAPES lets the suite probe one shape, not the whole panel.
  local panel n=0
  panel="$(canary_panel)"
  while IFS=$'\t' read -r label content; do
    [[ -n "$label" ]] || continue
    n=$((n + 1))
    [[ "$n" -gt "${FLOWKIT_CANARY_SHAPES:-99}" ]] && break
    if ! stage_one "flowkit-canary-$label.txt" "$content"; then
      return 2
    fi
    # the verdict comes from the hook git executes, never from a direct scanner
    # call: "the scanner would flag it" is not "the commit gets blocked".
    if out="$(cd "$target" && GIT_INDEX_FILE="$tmpidx" "$hookfile" 2>&1)"; then
      CANARY_REPORT+="  - $label: UNSEEN"$'\n'   # the commit would have gone through
      unseen+=("$label")
    elif grep -q "leaks found" <<<"$out"; then
      CANARY_REPORT+="  - $label: caught"$'\n'   # blocked, and blocked BY the secret
    else
      CANARY_REPORT+="  - $label: UNSEEN (hook failed without a leak verdict)"$'\n'
      unseen+=("$label")
    fi
  done <<< "$panel"

  # ${arr[*]:-} not ${arr[*]}: an EMPTY array (all shapes caught -> success) under
  # `set -u` is an "unbound variable" fatal in bash 3.2 (macOS system bash), the
  # very case that means the gate WORKS. Caught by CI (runner bash 3.2 vs dev 5.x).
  CANARY_UNSEEN="${unseen[*]:-}"
  [[ "${#unseen[@]}" -eq 0 ]] || return 1
  return 0
}

hookspath_pin_stale() { # $1 = target. 0 when wired before the local hooksPath pin existed (global hooksPath, no local pin).
  # Without the pin, a pin older than hooks-v0.2.0 (no no_auto_install) retries its
  # sync every run and reprints the hooksPath box; hooks still run, so this warns.
  local gp
  gp="$(git config --global core.hooksPath 2>/dev/null || true)"
  [[ -n "$gp" ]] || return 1
  [[ -z "$(git -C "$1" config --local --get core.hooksPath 2>/dev/null || true)" ]]
}

own_hooks_dir() { # $1 = target; the shared .git/hooks (a linked worktree resolves to its main checkout's)
  printf '%s/hooks\n' "$(git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
}

hookspath_moved() { # $1 = target; prints a LOCAL hooksPath that names another repo's .git/hooks
  # An absolute pin survives moving the folder: git keeps running the old copy until it is deleted.
  local lp own
  lp="$(git -C "$1" config --local --get core.hooksPath 2>/dev/null || true)"
  case "$lp" in /*/.git/hooks) ;; *) return 1 ;; esac
  own="$(own_hooks_dir "$1")"
  [[ "$lp" != "$own" ]] || return 1
  # same folder reached through a symlink (/tmp vs /private/tmp) is not a move
  [[ -d "$lp" && "$(cd "$lp" && pwd -P)" == "$(cd "$own" 2>/dev/null && pwd -P)" ]] && return 1
  printf '%s\n' "$lp"
}

lefthook_cfg_files() { # $1 = target; prints every config file referencing our remote, 1 if none
  local target="$1" f key found=1
  key="$(remote_key)"
  for f in lefthook.yml lefthook-local.yml; do
    if [[ -f "$target/$f" ]] && grep -qF "$key" "$target/$f"; then
      printf '%s\n' "$f"; found=0
    fi
  done
  return "$found"
}

lefthook_any_cfg() { # $1 = target; any lefthook config file, ours or the project's
  local f
  for f in lefthook.yml .lefthook.yml lefthook-local.yml; do [[ -f "$1/$f" ]] && return 0; done
  return 1
}

lock_root_job() { # $1 = dir; a lock-root job outside comments
  sed 's/#.*//' "$1/lefthook.yml" 2>/dev/null | grep -q 'lock-root'
}

lock_root_state() { # $1 = dir -> none | inactive | active
  # the job text stops nothing until git runs a pre-commit stub that calls lefthook
  lock_root_job "$1" || { echo none; return 0; }
  if hook_invokes_lefthook "$1" pre-commit; then echo active; else echo inactive; fi
}

ws_root_declared() { # $1 = dir; a workspace root before its first clone: an allowlist or a lock-root job
  [[ -f "$1/.workspace-allowed" ]] || lock_root_job "$1"
}

ws_root_empty() { # $1 = dir, $2 = its child repos (list_child_repos); the one test for an empty workspace
  [[ -z "$2" && -z "$(lefthook_cfg_files "$1")" ]] && ws_root_declared "$1"
}

lefthook_cfg_file() { # $1 = target; the first of lefthook_cfg_files
  local all
  all="$(lefthook_cfg_files "$1")" || return 1
  printf '%s\n' "${all%%$'\n'*}"
}

hook_invokes_lefthook() { # $1 = target, $2 = hook name; does the hook git will
  # ACTUALLY run invoke lefthook (directly, or via a chain wrapper delegating to
  # a lefthook stub in .git/hooks)?
  local target="$1" hook="$2" ehp file gitdir
  ehp="$(effective_hooks_dir "$target")"
  file="$ehp/$hook"
  # git skips a hook file that is not executable
  [[ -f "$file" && -x "$file" ]] || return 1
  grep -q lefthook "$file" && return 0
  if grep -q 'git rev-parse --git-dir' "$file"; then
    gitdir="$(git -C "$target" rev-parse --absolute-git-dir)"
    [[ -x "$gitdir/hooks/$hook" ]] && grep -q lefthook "$gitdir/hooks/$hook" && return 0
  fi
  # husky: git runs .husky/_/<hook>, a stub that sources `h`, which runs .husky/<hook>
  # where our delegation lives; reading only the stub gave a false RED
  # shellcheck disable=SC2016  # the pattern is literal shell text inside the stub
  if grep -qE 'dirname "\$0"|\$\(dirname' "$file" 2>/dev/null; then
    local up
    up="$(dirname "$ehp")/$hook"
    [[ -f "$up" ]] && grep -q lefthook "$up" && return 0
  fi
  return 1
}

verify_repo_hooks() { # $1 = target repo. EFFECTIVE-state verification.
  # config + effective hooksPath + real merged jobs + gitleaks + canary + no orphan
  # stubs; a hook in `hooks_skip` reports ok-skipped. Returns 0 active / 1 not.
  local target="$1" rc=0 cfg="" ehp gitdir hook f stubs=0 resolvable=0 canary_scope
  local skip_reason jobs
  ehp="$(effective_hooks_dir "$target")"
  gitdir="$(git -C "$target" rev-parse --absolute-git-dir)"
  echo "-- verify: effective hook state ($target)"
  if cfg="$(lefthook_cfg_file "$target")"; then
    echo "ok config: $cfg references $REMOTE_URL"
    # an ignored config never reaches a worktree on its own, and lefthook with no config passes in silence
    if git -C "$target" check-ignore -q lefthook.yml 2>/dev/null; then
      while IFS= read -r f; do
        if [[ ! -d "$f" ]] || lefthook_any_cfg "$f"; then continue; fi
        echo "x worktree $f: no lefthook.yml, its commits run no hooks -- run: flowkit hooks"; rc=1
      done < <(git -C "$target" worktree list --porcelain | sed -n 's/^worktree //p')
    fi
  else
    echo "x config: no lefthook.yml/lefthook-local.yml referencing $REMOTE_URL"
    rc=1
  fi
  # a security declaration is never dropped in silence: a hooks_skip key in a
  # format neither parser understands gets a loud WARN instead of being ignored
  if ship_hooks_skip_unparseable "$target"; then
    echo "! WARN: hooks_skip present but unparseable -- declaration ignored (use 'hooks_skip:' + indented '<hook>: \"reason\"' lines, or the one-line 'hooks_skip: <hook>: \"reason\"')"
  fi
  for hook in $FK_HOOKS; do
    skip_reason="$(ship_hooks_skip_reason "$target" "$hook")"
    if [[ -n "$skip_reason" ]]; then
      echo "ok $hook (skipped: $skip_reason) -- conscious skip declared in preship config hooks_skip"
      continue
    fi
    if hook_invokes_lefthook "$target" "$hook"; then
      echo "ok $hook: effective hooksPath invokes lefthook"
    else
      echo "x $hook: hooks NOT active -- the hook git runs ($ehp/$hook) never invokes lefthook"
      rc=1
    fi
  done
  # lefthook no longer installs on run (no_auto_install): a hook type the config
  # gained after wiring has no stub until flowkit hooks / upgrade --repin
  if [[ -n "$cfg" ]] && command -v lefthook >/dev/null 2>&1; then
    for hook in $(lefthook_hook_types "$target"); do
      case "$hook" in pre-commit|pre-push|commit-msg) continue ;; esac
      [[ -z "$(ship_hooks_skip_reason "$target" "$hook")" ]] || continue
      if hook_invokes_lefthook "$target" "$hook"; then
        echo "ok $hook: effective hooksPath invokes lefthook"
      else
        echo "x $hook: declared in the merged config but no lefthook stub in $ehp -- run: flowkit hooks (or flowkit upgrade --repin)"
        rc=1
      fi
    done
  fi
  # wiring can be perfect and the gate still INERT: the merged config must
  # resolve real jobs (field case: only lefthook-local.yml present -> 0 jobs)
  if [[ -n "$cfg" ]] && command -v lefthook >/dev/null 2>&1 \
     && [[ -z "$(ship_hooks_skip_reason "$target" pre-commit)" ]]; then
    jobs="$(lefthook_jobs_count "$target" pre-commit)"
    if [[ "$jobs" -gt 0 ]]; then
      resolvable=1
      echo "ok jobs: pre-commit resolves $jobs job(s) (lefthook dump)"
    else
      if [[ -f "$target/lefthook-local.yml" && ! -f "$target/lefthook.yml" ]]; then
        echo "x jobs: pre-commit resolves 0 jobs -- only personal overlay present; without a base config lefthook merges no jobs (lefthook 2.x ignores remotes in lefthook-local.yml: re-run flowkit hooks, or flowkit hooks --team to keep lefthook.yml personal)"
      else
        echo "x jobs: pre-commit resolves 0 jobs ('lefthook dump') -- the gate is inert (empty config or remotes cache never fetched; run: flowkit upgrade inside this repo to refresh it)"
      fi
      rc=1
    fi
  fi
  if command -v lefthook >/dev/null 2>&1; then
    echo "ok lefthook: $(tool_version lefthook) accessible"
  else
    echo "x lefthook: not found (brew install lefthook)"
    rc=1
  fi
  if command -v gitleaks >/dev/null 2>&1; then
    echo "ok gitleaks: $(tool_version gitleaks) accessible"
    if [[ -f "$target/.gitleaks.toml" ]]; then
      echo "ok gitleaks config: repo-local .gitleaks.toml (runs after the central rules, never instead of them)"
    else
      echo "ok gitleaks config: central (hooks/.gitleaks.toml via lefthook remotes)"
    fi
    # canary: prove efficacy, not wiring; the per-shape report names the rule that
    # stopped blocking
    if [[ -n "$(ship_hooks_skip_reason "$target" pre-commit)" ]]; then
      echo "- canary: skipped (pre-commit consciously skipped via hooks_skip)"
    else
      canary_secret_scan "$target"
      case "$?" in
        0) echo "ok canary: panel of synthetic secrets (one per central rule) ALL blocked by the effective pre-commit hook ($(gitleaks_config_label "$target"))${FLOWKIT_CANARY_SHAPES:+ [first $FLOWKIT_CANARY_SHAPES shape(s) only]}"
           printf '%s' "$CANARY_REPORT"
           canary_scope="$(gitleaks_allowlist_paths "$target")"
           [[ -n "$canary_scope" ]] && echo "  scope: NOT scanned at all -- $canary_scope(allowlisted by file TYPE, not by whether the value is an example: a REAL key pasted there commits clean)" ;;
        1) echo "x canary: shape(s) passed the effective pre-commit hook UNSEEN: $CANARY_UNSEEN ($(gitleaks_config_label "$target")) -- these central rules stopped blocking (central config missing from the hooks clone, inert config merging 0 jobs, or a hook crash without a leak verdict)"
           printf '%s' "$CANARY_REPORT"
           rc=1 ;;
        3) echo "x canary: no effective pre-commit hook -- git would run NOTHING at commit time (expected at $ehp/pre-commit)"
           rc=1 ;;
        4) echo "- canary: DEFERRED -- no commit yet (fresh repo); efficacy is probed from the first commit on. Wiring above is active (not a failure)." ;;
        *) echo "- canary: probe could not run -- efficacy unproven, wiring checks above still hold" ;;
      esac
    fi
  else
    echo "x gitleaks: not found -- secret scan will be skipped (brew install gitleaks)"
    rc=1
  fi
  # orphan stubs: lefthook hook files present while no config resolves --
  # lefthook errors out on every push instead of running jobs
  for f in "$ehp"/* "$gitdir"/hooks/*; do
    [[ -f "$f" ]] && grep -q lefthook "$f" 2>/dev/null && { stubs=1; break; }
  done
  if [[ "$stubs" == 1 ]]; then
    # any config lefthook resolves makes them live stubs: a workspace root's lock-root has no remote
    if [[ "$resolvable" == 0 ]] && lefthook_any_cfg "$target" && command -v lefthook >/dev/null 2>&1 \
       && ( cd "$target" && lefthook dump >/dev/null 2>&1 ); then
      resolvable=1
    fi
    if [[ "$resolvable" == 0 ]]; then
      echo "x orphan lefthook stubs -- they will break pushes; run: flowkit unhook"
      rc=1
    fi
  fi
  # displaced repo hook: backed up to <hook>.old and no longer run. Fail loudly:
  # "wired ok" would hide "your own hook is dead". A hooksPath elsewhere kills it too.
  local hk oldf
  for hk in $FK_HOOKS; do
    oldf="$gitdir/hooks/$hk.old"
    [[ -f "$oldf" ]] || continue
    if ! grep -qF "$hk.old" "$gitdir/hooks/$hk" 2>/dev/null; then
      echo "x displaced hook: a pre-existing $hk was replaced by wiring and no longer runs"
      echo "  (backed up at .git/hooks/$hk.old, NOT chained). Restore delegation (chain it) or"
      echo "  migrate its logic into lefthook / the ## preship config -- don't leave it silently dead."
      rc=1
    fi
  done
  local moved
  if moved="$(hookspath_moved "$target")"; then
    echo "x moved repo: local core.hooksPath still points at $moved"
    echo "  (the folder this repo lived in before); deleting that folder would turn the hooks off. Re-run: flowkit hooks"
    rc=1
  fi
  # staleness, not failure: the wiring works, it is just the older convention and
  # it costs ~30 lines of lefthook noise on every git operation in this repo
  if hookspath_pin_stale "$target"; then
    echo "! stale wiring: no local core.hooksPath pin; on a hooks pin older than hooks-v0.2.0 lefthook"
    echo "  retries its sync every run (the repeated 'core.hooksPath is set globally' block). Re-run: flowkit hooks"
  fi
  [[ "$VERIFY_CODE" == 1 ]] && { verify_code_push "$target" || rc=1; }
  if [[ "$rc" -eq 0 ]]; then
    echo "-- verify: PASS (hooks active end-to-end)"
  else
    echo "-- verify: FAIL -- hooks are NOT fully active in this repo"
  fi
  return "$rc"
}

verify_code_push() { # $1 = target; --code: the effective pre-push on a push that touches code, no remote involved
  local target="$1" f out rc line files
  # hand-written source first (git sorts .env.example and _generated/ ahead of src/); else anything the gate does not skip as docs
  files="$(git -C "$target" ls-files)"
  f="$(grep -E '\.(ts|tsx|js|jsx|mjs|cjs|vue|svelte|astro|py|rs|go|rb|swift|kt|java|php|c|cc|cpp|cs)$' <<< "$files" \
    | grep -m1 -vE '(^|/)(_generated|generated|node_modules|dist|build|vendor)/|\.d\.ts$|\.min\.js$' || true)"
  [[ -n "$f" ]] || while IFS= read -r line; do
    if [[ -n "$line" ]] && ! fk_docs_only "$line"; then f="$line"; break; fi
  done <<< "$files"
  if [[ -z "$f" ]]; then echo "- code push: no tracked source file to simulate with"; return 0; fi
  command -v lefthook >/dev/null 2>&1 || { echo "x code push: lefthook not found"; return 1; }
  # the gate reads FK_PUSH_FILES; pins before hooks-v0.4.6 read lefthook's --file
  out="$(cd "$target" && FK_PUSH_FILES="$f" lefthook run pre-push --file "$f" < /dev/null 2>&1)"; rc=$?
  if [[ "$rc" -ne 0 ]]; then
    echo "x code push: the effective pre-push FAILED on $f (exit $rc) -- last lines:"
    printf '%s\n' "$out" | tail -n 12 | sed 's/^/  /'
    return 1
  fi
  line="$(grep -o 'pre-push ok:.*' <<< "$out" | head -1 || true)"
  if [[ -n "$line" ]]; then
    echo "ok code push: $line (simulated on $f, nothing pushed)"
  elif grep -q "no preship config block" <<< "$out"; then
    echo "! code push: passes, but the repo has no '## preship config' block, so lint and typecheck did not run"
  else
    echo "x code push: exit 0 but the gate printed no 'pre-push ok:' line -- it may not have run (hooks pinned before hooks-v0.4.5?)"
    return 1
  fi
}

# ── global chain wrappers: report a lefthook stub in their place, put them back ──
check_global_wrappers() { # flowkit check: silent with no global hooksPath
  local st stale
  st="$(global_hookspath_status)"
  case "$st" in
    none) ;;
    chained)
      stale="$(stale_wrappers)"
      if [[ -n "$stale" ]]; then bad "global chain wrapper(s) from an older flowkit: ${stale% } -- run: flowkit hooks --restore-wrappers"
      else note "ok global chain wrappers"; fi ;;
    *) bad "$(wrappers_broken_msg "${st#broken:}")" ;;
  esac
}

run_restore_wrappers() {
  local gp st stale hook file bak
  st="$(global_hookspath_status)"
  [[ "$st" == none ]] && { echo "ok no global core.hooksPath: nothing to restore"; exit 0; }
  gp="$(global_hooks_dir)"
  stale="$(stale_wrappers)"
  [[ "$st" == chained && -z "$stale" ]] && { echo "ok chain wrappers intact in $gp"; exit 0; }
  mkdir -p "$gp"
  for hook in $FK_HOOKS; do
    # broken (stub, missing) or written by an older flowkit, which would keep its old commit-msg filter
    [[ " ${st#broken:} $stale " == *" $hook "* ]] || continue
    file="$gp/$hook"
    if [[ -e "$file" ]]; then
      bak="$file.replaced-$(date +%Y%m%d%H%M%S).bak"
      mv "$file" "$bak" && echo "-> $hook: the file it replaced is kept as $bak"
    fi
    chain_wrapper_body "$hook" > "$file" && chmod +x "$file" && echo "-> restored chain wrapper: $file"
  done
  if [[ "$(global_hookspath_status)" == chained ]]; then
    echo "ok chain wrappers restored; repos wired with flowkit hooks run their hooks again"
  else
    echo "x chain wrappers still broken in $gp"; exit 1
  fi
}
