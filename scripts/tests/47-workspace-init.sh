# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit workspace init (#352): templates, the lock and its canary, an empty workspace ──

if command -v lefthook >/dev/null 2>&1; then
  # field state: a global core.hooksPath of chain wrappers, isolated from the machine's config
  WI_HOOKS="$TMP/wi-global-hooks"; chain_wrappers "$WI_HOOKS" legacy; cp -R "$WI_HOOKS" "$TMP/wi-global-hooks.orig"
  WI_GCFG="$TMP/wi-gitconfig"; : > "$WI_GCFG"
  git config --file "$WI_GCFG" core.hooksPath "$WI_HOOKS"
  wi_fk() { GIT_CONFIG_GLOBAL="$WI_GCFG" HOME="$TMP/wi-home" "$FLOWKIT" "$@" < /dev/null; }
  wi_commit() { # $1 = repo, $2 = file; a real commit through the hooks git runs
    printf 'x\n' > "$1/$2"
    GIT_CONFIG_GLOBAL="$WI_GCFG" git -C "$1" add -f "$2" \
      && GIT_CONFIG_GLOBAL="$WI_GCFG" git -C "$1" -c user.email=t@t.t -c user.name=t commit -qm "$2" >/dev/null 2>&1
  }

  WI="$TMP/wi-ws"; mkdir -p "$WI"; make_repo "$WI/api"; git -C "$WI/api" remote add origin git@github.com:Acme/api.git
  wi_fk workspace init demo "$WI" > "$TMP/wi1.log" 2>&1; rc=$?
  m="$(missing_lines "$TMP/wi1.log" '-> git init' '-> wrote .gitignore' '-> wrote lefthook.yml' '-> wrote setup.sh' \
    'repos.txt: api acme/api' 'lock-root active' 'ok lock-root canary: a commit without WORKSPACE_INDEX=1 is rejected' \
    'ok lock-root canary: WORKSPACE_INDEX=1 commits an allowed path' \
    'ok lock-root canary: a path outside .workspace-allowed is rejected even with WORKSPACE_INDEX=1')"
  if [[ "$rc" -eq 0 && -z "$m" && -x "$WI/setup.sh" ]] && grep -q '^# demo$' "$WI/README.md" \
     && [[ ! -e "$WI/flowkit-canary-lock-root.txt" && -z "$(find "$WI/.git" -maxdepth 1 -name 'flowkit-canary-index.*')" ]]; then
    ok "workspace init: git init, every template written, repos.txt from the clone here, lock proved by its canary, no probe left behind"
  else
    nope "workspace init: (rc=$rc, missing:$m, see $TMP/wi1.log): $(tr "\n" "|" < "$TMP/wi1.log")"
  fi

  # the lock, through real commits: no escape rejected, escape passes, outside path rejected even with it
  GIT_CONFIG_GLOBAL="$WI_GCFG" git -C "$WI" add -A
  if ! GIT_CONFIG_GLOBAL="$WI_GCFG" git -C "$WI" -c user.email=t@t.t -c user.name=t commit -qm index >/dev/null 2>&1 \
     && WORKSPACE_INDEX=1 GIT_CONFIG_GLOBAL="$WI_GCFG" git -C "$WI" -c user.email=t@t.t -c user.name=t commit -qm index >/dev/null 2>&1 \
     && ! WORKSPACE_INDEX=1 wi_commit "$WI" stray.txt \
     && diff -r "$WI_HOOKS" "$TMP/wi-global-hooks.orig" >/dev/null; then
    ok "workspace init: real commits match the canary (index needs WORKSPACE_INDEX=1, stray.txt rejected with it); global wrappers untouched"
  else
    nope "workspace init: real commits disagree with the canary, or global wrappers changed"
  fi
  GIT_CONFIG_GLOBAL="$WI_GCFG" git -C "$WI" rm -q --cached stray.txt >/dev/null 2>&1; rm -f "$WI/stray.txt"

  # a killed earlier run left its probe file and temp index: the re-run sweeps them first
  printf 'mine\n' > "$WI/README.md"; printf 'x\n' > "$WI/flowkit-canary-lock-root.txt"; : > "$WI/.git/flowkit-canary-index.99999"
  wi_fk workspace init demo "$WI" > "$TMP/wi2.log" 2>&1; rc=$?
  if [[ "$rc" -eq 0 ]] && grep -q -- '-> kept README.md (exists)' "$TMP/wi2.log" && [[ "$(cat "$WI/README.md")" == mine ]] \
     && grep -q 'lock-root already active' "$TMP/wi2.log" && grep -q 'ok lock-root canary: a commit without' "$TMP/wi2.log" \
     && [[ ! -e "$WI/flowkit-canary-lock-root.txt" && ! -e "$WI/.git/flowkit-canary-index.99999" ]]; then
    ok "workspace init: a re-run keeps every file that exists, finds the lock active, sweeps a killed run's leftovers"
  else
    nope "workspace init: re-run overwrote a file or rewired (rc=$rc, see $TMP/wi2.log): $(tr "\n" "|" < "$TMP/wi2.log")"
  fi

  # an empty workspace: prompt hooks reports a workspace, and flowkit hooks installs only the lock
  WE2="$TMP/wi-empty"; wi_fk workspace init empty "$WE2" > /dev/null 2>&1
  wi_fk prompt hooks "$WE2" > "$TMP/wi3.log" 2>&1
  # shellcheck disable=SC2016  # literal backticks in the expected text
  if grep -q 'empty (no sub-repos cloned yet); root lock-root job: active' "$TMP/wi3.log" && grep -q 'nothing to do here' "$TMP/wi3.log" \
     && ! grep -q 'Run `flowkit hooks`' "$TMP/wi3.log"; then
    ok "prompt hooks: an empty workspace is a workspace with nothing to do, not a repo to wire"
  else
    nope "prompt hooks: empty workspace treated as a plain repo (see $TMP/wi3.log): $(tr "\n" "|" < "$TMP/wi3.log")"
  fi
  rm -f "$WE2/.git/hooks/pre-commit"
  (cd "$WE2" && wi_fk hooks) > "$TMP/wi4.log" 2>&1; rc=$?
  if [[ "$rc" -eq 0 ]] && grep -q 'lock-root active' "$TMP/wi4.log" && ! grep -q 'remotes' "$WE2/lefthook.yml" \
     && [[ ! -e "$WE2/lefthook-local.yml" ]]; then
    ok "hooks at an empty workspace root: installs only the lock, never the central hooks"
  else
    nope "hooks at an empty workspace root wired central hooks or failed (rc=$rc, see $TMP/wi4.log)"
  fi

  # an allowlist with no lock-root job and no clones is a workspace root too: flowkit hooks names the fix
  WA="$TMP/wi-allow-only"; make_repo "$WA"; printf '.gitignore\n' > "$WA/.workspace-allowed"
  (cd "$WA" && wi_fk hooks) > "$TMP/wi7.log" 2>&1; rc=$?
  if [[ "$rc" -ne 0 ]] && grep -q 'run flowkit workspace init <name>' "$TMP/wi7.log" && [[ ! -e "$WA/lefthook.yml" ]]; then
    ok "hooks at an allowlist-only root: no central hooks, exits naming flowkit workspace init"
  else
    nope "hooks at an allowlist-only root wired something (rc=$rc, see $TMP/wi7.log)"
  fi

  # the .gitignore allowlist and .workspace-allowed name the same index files
  T="$REPO_DIR/scripts/templates/workspace"
  if [[ "$(sed -n 's/^!//p' "$T/gitignore.tmpl")" == "$(grep -v '^#' "$T/workspace-allowed.tmpl")" ]]; then
    ok "workspace templates: .gitignore unignores exactly the paths .workspace-allowed admits"
  else
    nope "workspace templates: gitignore.tmpl and workspace-allowed.tmpl name different index files"
  fi

  # refusals: a folder inside another repo, a bad name, a lefthook.yml with no lock-root job
  mkdir -p "$WI/api/sub"
  if ! wi_fk workspace init x "$WI/api/sub" > "$TMP/wi5.log" 2>&1 && grep -q 'is inside the repo' "$TMP/wi5.log" \
     && ! wi_fk workspace init 'bad name' "$TMP/wi-bad" > /dev/null 2>&1; then
    ok "workspace init: refuses a folder inside another repo and a name with spaces"
  else
    nope "workspace init: nested folder or bad name accepted (see $TMP/wi5.log)"
  fi
  WK="$TMP/wi-keep"; make_repo "$WK"; printf 'pre-commit:\n  jobs:\n    - name: fmt\n      run: true\n' > "$WK/lefthook.yml"
  wi_fk workspace init keep "$WK" > "$TMP/wi6.log" 2>&1; rc=$?
  if [[ "$rc" -eq 1 ]] && grep -q 'lefthook.yml exists without a lock-root job' "$TMP/wi6.log" && grep -q 'fmt' "$WK/lefthook.yml"; then
    ok "workspace init: a lefthook.yml with no lock-root job is kept and named, exit 1"
  else
    nope "workspace init: existing lefthook.yml (rc=$rc, see $TMP/wi6.log): $(tr "\n" "|" < "$TMP/wi6.log")"
  fi
else
  echo "-- 47-workspace-init: skipped (needs lefthook)"
fi
