# shellcheck shell=bash
# shellcheck disable=SC2034  # BASE_YML/INSTALL/FLOWKIT and the hook paths are consumed by sibling modules
# Shared state + assert helpers for the modules in this directory.
# Sourced FIRST by scripts/test-hooks.sh (which sets $REPO_DIR); every module
# then runs in the same shell and shares $TMP, the counters and these helpers.

BASE_YML="$REPO_DIR/hooks/lefthook-base.yml"
INSTALL="$REPO_DIR/scripts/install.sh"
FLOWKIT="$REPO_DIR/bin/flowkit"
# jobs are scripts with real argv: tests call them by path, from a fixture dir
HOOKS="$REPO_DIR/.lefthook"
WRAPPER="$HOOKS/pre-push/preship-config-gate.sh"
NUDGE_SH="$HOOKS/pre-push/docs-nudge.sh"
CMSG_SH="$HOOKS/commit-msg/strip-agent-attribution.sh"
PP_HOOK="$HOOKS/pre-push/gitleaks-pushed.sh"
TN_HOOK="$HOOKS/pre-push/tasks-archive-nudge.sh"
LH_HOOK="$HOOKS/pre-commit/lint-health-staged.sh"
LOCK_HOOK="$HOOKS/pre-commit/lockfile-canary-nudge.sh"
DB_HOOK="$HOOKS/pre-commit/default-branch-nudge.sh"
ENV_HOOK="$HOOKS/pre-commit/block-env-files.sh"
LC_HOOK="$HOOKS/pre-commit/loc-warning.sh"
GG="$REPO_DIR/hooks/harness/git-guard.sh"
TMP="$(mktemp -d)"
# Keep the fixtures when the suite FAILS, wipe them when it passes. The logs
# install.sh and verify write per fixture are the only evidence a red run
# leaves, and re-deriving them by hand is what let a flake survive for months
# (docs/FEATURES/CANARY_DETERMINISM.md). Printing the path unconditionally lets
# CI collect it; FLOWKIT_KEEP_TMP=1 forces keeping even on green.
echo "[keep-tmp] TMP=$TMP"
trap '[ -n "${FLOWKIT_KEEP_TMP:-}" ] || [ "${FAIL:-0}" -ne 0 ] || rm -rf "$TMP"' EXIT

# The machine's git config stays out, as in CI: a config hook there (repokit) also runs in the
# fixtures, and core.hooksPath=/dev/null does not turn it off. A module that needs one sets its own.
printf '[init]\n\tdefaultBranch = main\n' > "$TMP/gitconfig"
export GIT_CONFIG_GLOBAL="$TMP/gitconfig"

# Point lefthook `remotes` at a MINIMAL local repo, not github. The canary and
# verify tests run the effective hook, which fetches the remote config; hitting
# github made the suite flaky (~1/6) and, under heavy testing, rate-limited to
# consistent failure. This local git_url clones offline and deterministic. It
# carries only the two hook configs, committed on main -- no full-repo clone
# side effects. Fixtures reference $REMOTE_URL (never a hardcoded github URL) so
# lefthook_cfg_file matches.
FF_REMOTE="$TMP/ff-remote"
mkdir -p "$FF_REMOTE/hooks"
cp "$REPO_DIR/hooks/lefthook-base.yml" "$FF_REMOTE/hooks/"
cp "$REPO_DIR/hooks/.gitleaks.toml" "$FF_REMOTE/hooks/"
cp -R "$REPO_DIR/.lefthook" "$FF_REMOTE/"
git -C "$FF_REMOTE" init -q -b main
git -C "$FF_REMOTE" add -A
git -C "$FF_REMOTE" -c user.email=t@t.t -c user.name=t commit -q -m hooks
export REMOTE_URL="$FF_REMOTE"
# hooks-v* tags are read here too, so a tag in the real clone never pins a
# fixture to a ref the offline remote lacks
export HOOKS_TAG_SRC="$FF_REMOTE"
# --upgrade fetches the skills clone's origin and asks brew: a throwaway clone of
# the offline remote and a silent brew keep the suite offline and out of your checkout.
# The nested tool-skips run inherits the parent's (FLOWKIT_SUITE_SHARED), never a user's dir.
if [[ -z "${FLOWKIT_SUITE_SHARED:-}" || ! -d "${FLOWKIT_SUITE_SHARED:-}/skills-clone" ]]; then
  export FLOWKIT_SUITE_SHARED="$TMP/suite-shared"
  git clone -q "$FF_REMOTE" "$FLOWKIT_SUITE_SHARED/skills-clone"
  mkdir -p "$FLOWKIT_SUITE_SHARED/bin"
  printf '#!/bin/sh\nexit 0\n' > "$FLOWKIT_SUITE_SHARED/bin/brew"; chmod +x "$FLOWKIT_SUITE_SHARED/bin/brew"
  export PATH="$FLOWKIT_SUITE_SHARED/bin:$PATH"
fi
export FLOWKIT_SKILLS_CLONE="$FLOWKIT_SUITE_SHARED/skills-clone"


PASS=0; FAIL=0
missing_lines() { # $1 = file, rest = required literals -> prints the absent ones
  # A chained `grep -q A && grep -q B` assertion reports "something is missing"
  # and makes the reader re-derive which. Naming it costs one call.
  local f="$1"; shift; local p out=""
  for p in "$@"; do grep -qF -- "$p" "$f" 2>/dev/null || out="$out '$p'"; done
  printf '%s' "$out"
}
missing_ids() { # $1 = scan log, rest = "RULE|where" -> prints the pairs with no finding of that rule there
  # A label match passes even when a rule is renumbered; the id is what reports and ignore files keep.
  local f="$1"; shift; local p out=""
  for p in "$@"; do
    awk -v id="${p%%|*}" -v at="${p#*|}" '$1 ~ "^" id "-[0-9a-f]+$" && $2 == at { hit = 1 } END { exit !hit }' "$f" 2>/dev/null \
      || out="$out '$p'"
  done
  printf '%s' "$out"
}

ok()   { echo "✓ $*"; PASS=$((PASS + 1)); }
nope() { echo "✗ $*"; FAIL=$((FAIL + 1)); }
wait_for() { # $1 = tenths of a second, rest = command; 0 once it succeeds, 1 on timeout
  local n="$1"; shift
  while (( n-- > 0 )); do "$@" && return 0; sleep 0.1; done
  "$@"
}

stub_missing() { # $1 = command -> prints a dir to put first on PATH where it exits 127
  local d="$TMP/missing-$1"
  mkdir -p "$d"; printf '#!/bin/sh\necho "%s: command not found" >&2\nexit 127\n' "$1" > "$d/$1"; chmod +x "$d/$1"
  echo "$d"
}
git_t() { local d="$1"; shift; git -C "$d" -c user.email=t@t.t -c user.name=t -c core.hooksPath=/dev/null "$@"; }
make_repo() { # $1 = dir -- git repo with one commit
  mkdir -p "$1"
  git -C "$1" init -q
  # CI runners have no init.defaultBranch: pin main so fixtures never depend on the machine
  git -C "$1" symbolic-ref HEAD refs/heads/main
  git -C "$1" -c user.email=t@t.t -c user.name=t commit -q --allow-empty -m init
}
make_fixture() { # $1 = dir; CLAUDE.md content on stdin
  mkdir -p "$1"
  git -C "$1" init -q
  cat > "$1/CLAUDE.md"
}
bash_hook_json() { # $1 = shell command, [$2 = cwd] → PreToolUse(Bash) JSON on stdout
  python3 -c 'import json,sys
d={"tool_name":"Bash","tool_input":{"command":sys.argv[1]}}
if sys.argv[2]: d["cwd"]=sys.argv[2]
print(json.dumps(d))' "$1" "${2:-}"
}
run_gg() { bash_hook_json "$1" "${2:-}" | bash "$GG" > "$TMP/out.log" 2> "$TMP/err.log"; }
chain_wrappers() { # $1 = dir, $2 = "legacy" for the delegate-only wrapper (frozen in fixtures-legacy-chain-wrapper.sh) older machines still carry
  mkdir -p "$1"
  # shellcheck source=/dev/null
  ( FK_LIB_DIR="$REPO_DIR/.lefthook/lib"; . "$FK_LIB_DIR/common.sh"; . "$REPO_DIR/scripts/lib/util.sh"; . "$REPO_DIR/scripts/lib/repo-wire.sh"
    for h in $FK_HOOKS; do
      if [[ "${2:-}" == legacy ]]; then sed "s/@HOOK@/$h/" "$REPO_DIR/scripts/tests/fixtures-legacy-chain-wrapper.sh" > "$1/$h"
      else chain_wrapper_body "$h" > "$1/$h"; fi
      chmod +x "$1/$h"
    done )
}
own_job_yml() { # $1 = file; a project's own lefthook config: one job, no remote, no lock-root
  printf 'pre-commit:\n  jobs:\n    - name: fmt\n      run: "true"\n' > "$1"
}
lock_root_yml() { # $1 = file, appended; the lock-root pre-commit job a workspace root carries
  # shellcheck disable=SC2016  # literal hook text
  printf 'pre-commit:\n  jobs:\n    - name: lock-root\n      run: test "$WORKSPACE_INDEX" = 1\n' >> "$1"
}
fake_lock_stub() { # $1 = repo; the lock git runs: pinned .git/hooks with an executable lefthook stub
  git -C "$1" config core.hooksPath "$1/.git/hooks"
  printf '#!/bin/sh\nlefthook run pre-commit "$@"\n' > "$1/.git/hooks/pre-commit"; chmod +x "$1/.git/hooks/pre-commit"
}
remotes_yml() { # $1 = file, $2 = git_url, $3 = ref, [$4 = refetch_frequency] -> our remotes item
  { printf 'remotes:\n  - git_url: %s\n    ref: %s\n' "$2" "$3"
    [ -z "${4:-}" ] || printf '    refetch_frequency: %s\n' "$4"
    printf '    configs:\n      - hooks/lefthook-base.yml\n'; } > "$1"
}
