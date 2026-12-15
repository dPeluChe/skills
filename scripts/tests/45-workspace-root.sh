# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/REPO_DIR/INSTALL/FLOWKIT come from 00-helpers.sh via the runner
# ── workspace roots (#350): lock-root that git never runs, team mode, verify at a locked root ──

if command -v lefthook >/dev/null 2>&1 && command -v gitleaks >/dev/null 2>&1; then
  # field state: a global core.hooksPath of chain wrappers that delegate to .git/hooks
  WR_HOOKS="$TMP/wr-global-hooks"; mkdir -p "$WR_HOOKS"
  for h in pre-commit pre-push commit-msg; do
    # shellcheck disable=SC2016  # literal hook text
    printf '#!/bin/sh\nl="$(git rev-parse --git-dir)/hooks/%s"\n[ -x "$l" ] && exec "$l" "$@"\nexit 0\n' "$h" > "$WR_HOOKS/$h"
    chmod +x "$WR_HOOKS/$h"
  done
  WR_GCFG="$TMP/wr-gitconfig"; : > "$WR_GCFG"
  git config --file "$WR_GCFG" core.hooksPath "$WR_HOOKS"
  git config --file "$WR_GCFG" core.excludesFile "$TMP/wr-global-ignore"
  cp -R "$WR_HOOKS" "$TMP/wr-global-hooks.orig"

  wr() { # isolated global config; rest = install.sh args
    FLOWKIT_CANARY_SHAPES=1 AGENTS_SKILLS_DIR="$TMP/wr-agents" CLAUDE_SKILLS_DIR="$TMP/wr-claude" \
      GIT_CONFIG_GLOBAL="$WR_GCFG" bash "$INSTALL" "$@" > "$TMP/out.log" 2> "$TMP/err.log" < /dev/null
  }
  wr_fk() { GIT_CONFIG_GLOBAL="$WR_GCFG" "$FLOWKIT" "$@"; }
  wr_commit() { # $1 = repo, $2 = file; a real commit through the hooks git runs
    printf 'x\n' > "$1/$2"
    GIT_CONFIG_GLOBAL="$WR_GCFG" git -C "$1" add -f "$2" \
      && GIT_CONFIG_GLOBAL="$WR_GCFG" git -C "$1" -c user.email=t@t.t -c user.name=t commit -qm "$2" >/dev/null 2>&1
  }
  # shellcheck disable=SC2016  # literal hook text
  WR_LOCK='pre-commit:\n  jobs:\n    - name: lock-root\n      run: test "$WORKSPACE_INDEX" = 1\n'

  # a root with the lock-root job in lefthook.yml and a sub-repo that tracks its own remotes block
  WR="$TMP/wr-ws"; make_repo "$WR"; make_repo "$WR/app"
  printf '*\n!.gitignore\n!lefthook.yml\n' > "$WR/.gitignore"
  # shellcheck disable=SC2059  # the format is the fixture text
  printf "$WR_LOCK" > "$WR/lefthook.yml"
  git_t "$WR" add .gitignore lefthook.yml; git_t "$WR" commit -qm index
  remotes_yml "$WR/app/lefthook.yml" "$REMOTE_URL" main 24h
  git_t "$WR/app" add lefthook.yml; git_t "$WR/app" commit -qm hooks

  # (1) the job text alone: workspace-health and prompt hooks must not call it a lock
  wr_fk workspace-health "$WR" > "$TMP/wr1.log" 2>&1; rc=$?
  if [[ "$rc" -eq 1 ]] && grep -q "x lock-root job in lefthook.yml, but git runs no pre-commit stub" "$TMP/wr1.log" \
     && grep -q "flowkit hooks --lock-root" "$TMP/wr1.log"; then
    ok "workspace-health: a lock-root job with no stub git runs is a finding with its fix (exit 1)"
  else
    nope "workspace-health: inactive lock-root not caught (rc=$rc, see $TMP/wr1.log)"
  fi
  if wr_commit "$WR" probe1.txt; then
    ok "workspace root: with no stub, a commit at the root really passes (the state the finding names)"
  else
    nope "workspace root: the unwired fixture already blocks commits (fixture is wrong)"
  fi
  wr_fk prompt hooks "$WR" > "$TMP/wr2.log" 2>&1
  if grep -q "root lock-root job: inactive" "$TMP/wr2.log" && grep -q "flowkit hooks --lock-root" "$TMP/wr2.log"; then
    ok "prompt hooks: an inactive lock-root is reported as inactive with its fix"
  else
    nope "prompt hooks: inactive lock-root reported as yes or with no fix (see $TMP/wr2.log)"
  fi

  # (2) flowkit hooks --team at the root: the root's own stub, nothing written in a sub-repo that tracks its remotes
  if wr --repo "$WR" --team; then
    if [[ ! -f "$WR/app/lefthook-local.yml" ]] && grep -q "lock-root active" "$TMP/out.log"; then
      ok "hooks --team at a root: no lefthook-local.yml in a sub-repo that tracks its remotes; root lock-root installed"
    else
      nope "hooks --team at a root: overlay written or root lock not installed (see $TMP/out.log)"
    fi
  else
    nope "hooks --team at a root exited non-zero (see $TMP/out.log)"
  fi
  if ! wr_commit "$WR" probe2.txt \
     && WORKSPACE_INDEX=1 wr_commit "$WR" probe3.txt \
     && diff -r "$WR_HOOKS" "$TMP/wr-global-hooks.orig" >/dev/null; then
    ok "workspace root: after wiring a root commit is rejected, the escape passes, global wrappers untouched"
  else
    nope "workspace root: lock not enforced, escape broken, or global wrappers changed"
  fi
  wr --repo "$WR" --verify; rc=$?
  if [[ "$rc" -eq 0 ]] && grep -q "ok lock-root" "$TMP/out.log" && grep -q "verify: effective hook state (.*/wr-ws/app)" "$TMP/out.log" \
     && ! grep -q "without a leak verdict" "$TMP/out.log"; then
    ok "verify at a workspace root: checks the lock and each sub-repo, no canary against the lock"
  else
    nope "verify at a workspace root: false failure (rc=$rc, see $TMP/out.log)"
  fi
  wr_fk workspace-health "$WR" > "$TMP/wr3.log" 2>&1
  if ! grep -q "lock-root job in lefthook.yml, but" "$TMP/wr3.log"; then
    ok "workspace-health: an installed lock-root is no longer a finding"
  else
    nope "workspace-health: still flags an active lock-root (see $TMP/wr3.log)"
  fi

  # (3) --lock-root on a root with no sub-repo yet
  WRE="$TMP/wr-empty"; make_repo "$WRE"
  # shellcheck disable=SC2059
  printf "$WR_LOCK" > "$WRE/lefthook.yml"
  if wr --repo "$WRE" --lock-root && [[ "$(git -C "$WRE" config --local core.hooksPath)" == "$(git -C "$WRE" rev-parse --absolute-git-dir)/hooks" ]]; then
    ok "hooks --lock-root: pins this repo's .git/hooks and installs the stub, even with no sub-repo yet"
  else
    nope "hooks --lock-root failed or left no local pin (see $TMP/out.log)"
  fi
  # stubs serving a project's own config (no lock-root, no central remote) are live, not orphans
  WRO="$TMP/wr-own"; make_repo "$WRO"
  printf 'pre-commit:\n  jobs:\n    - name: fmt\n      run: "true"\n' > "$WRO/lefthook.yml"
  ( cd "$WRO" && GIT_CONFIG_GLOBAL="$TMP/wr-none" lefthook install >/dev/null 2>&1 )
  wr --repo "$WRO" --verify
  if [[ -x "$WRO/.git/hooks/pre-commit" ]] && grep -q "verify: effective hook state" "$TMP/out.log" \
     && ! grep -q "orphan lefthook stubs" "$TMP/out.log"; then
    ok "verify: stubs serving the repo's own lefthook config are not called orphans (no unhook advice)"
  else
    nope "verify: live stubs called orphans, unhook advice would disable them (see $TMP/out.log)"
  fi
  # same for flowkit about with the dot-named config lefthook also reads
  WRD="$TMP/wr-dot"; make_repo "$WRD"
  printf 'pre-commit:\n  jobs:\n    - name: fmt\n      run: "true"\n' > "$WRD/.lefthook.yml"
  ( cd "$WRD" && GIT_CONFIG_GLOBAL="$TMP/wr-none" lefthook install >/dev/null 2>&1 )
  ( cd "$WRD" && wr_fk about ) > "$TMP/wr-about.log" 2>&1
  if [[ -x "$WRD/.git/hooks/pre-commit" ]] && grep -q "This repo (wr-dot)" "$TMP/wr-about.log" \
     && ! grep -q "orphan stubs" "$TMP/wr-about.log"; then
    ok "about: stubs serving a .lefthook.yml get no orphan/unhook hint"
  else
    nope "about: .lefthook.yml stubs called orphans (see $TMP/wr-about.log)"
  fi

  # --team refusing a tracked lefthook.yml without remotes writes nothing at all
  WRT="$TMP/wr-team-tracked"; make_repo "$WRT"
  printf 'pre-commit:\n  jobs:\n    - name: fmt\n      run: "true"\n' > "$WRT/lefthook.yml"
  git_t "$WRT" add lefthook.yml; git_t "$WRT" commit -qm own
  wr_before="$(cd "$WRT" && find . -path ./.git/objects -prune -o -type f -print | sort | xargs cksum)"
  if ! wr --repo "$WRT" --team \
     && [[ "$wr_before" == "$(cd "$WRT" && find . -path ./.git/objects -prune -o -type f -print | sort | xargs cksum)" ]] \
     && grep -q "ignores remotes in lefthook-local.yml" "$TMP/out.log"; then
    ok "--team refusal: exit 1 and no file written (no stubs, baseline, CLAUDE files, overlay)"
  else
    nope "--team refusal left partial files or exited 0 (see $TMP/out.log)"
  fi

  # (4) a root that also declares the central hooks: the canary runs past the lock with its escape
  WRV="$TMP/wr-central"; make_repo "$WRV"; make_repo "$WRV/svc"
  remotes_yml "$WRV/lefthook.yml" "$REMOTE_URL" main 24h
  # shellcheck disable=SC2059
  printf "$WR_LOCK" >> "$WRV/lefthook.yml"
  if wr --repo "$WRV" --include-parent && grep -q "ok canary" "$TMP/out.log" \
     && ! grep -q "x canary" "$TMP/out.log"; then
    ok "verify at a root that also runs the central hooks: the canary judges the secret jobs past the lock"
  else
    nope "verify at a locked root: canary failed against the lock (see $TMP/out.log)"
  fi
else
  echo "- workspace-root tests skipped (need lefthook and gitleaks)"
fi
