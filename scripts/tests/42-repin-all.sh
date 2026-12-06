# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/INSTALL/FLOWKIT/FF_REMOTE come from 00-helpers.sh via the runner
# ── upgrade --repin --all: plan every repo under a folder, then apply ────────

if command -v lefthook >/dev/null 2>&1 && command -v gitleaks >/dev/null 2>&1; then
  RA_SRC="$TMP/ra-remote"; RA_TREE="$TMP/ra-tree"; RA_GCFG="$TMP/ra-gitconfig"; : > "$RA_GCFG"
  git clone -q "$FF_REMOTE" "$RA_SRC"
  git -C "$RA_SRC" tag hooks-v0.1.0; git -C "$RA_SRC" tag hooks-v0.2.0
  RA_BIN="$TMP/ra-bin"; RA_GHLOG="$TMP/ra-gh.log"; mkdir -p "$RA_BIN"; : > "$RA_GHLOG"
  # gh stub: authenticated, only fake/prot has classic protection, pr create answers with a URL
  cat > "$RA_BIN/gh" <<EOF
#!/bin/sh
echo "\$*" >> "$RA_GHLOG"
case "\$1 \$2" in
  "auth status") exit 0 ;;
  "api repos/fake/prot/branches/main/protection"|"api repos/fake/brfail/branches/main/protection") echo '{}'; exit 0 ;;
  "pr create") while [ \$# -gt 0 ]; do [ "\$1" = -R ] && echo "https://github.com/\$2/pull/1"; shift; done; exit 0 ;;
esac
case "\$2" in */rules/branches/*) echo 0; exit 0 ;; esac
exit 1
EOF
  chmod +x "$RA_BIN/gh"

  ra_repo() { # $1 = dir, $2 = config basename or "none", $3 = tracked (1/0); wired to $RA_SRC at hooks-v0.1.0
    make_repo "$1"
    # CI's git has no init.defaultBranch: the plan treats main and master alike, the asserts say main
    git -C "$1" branch -M main
    git -C "$1" config user.email t@t.t; git -C "$1" config user.name t
    [[ "$2" == none ]] && return 0
    remotes_yml "$1/$2" "$RA_SRC" hooks-v0.1.0
    if [[ "$3" == 1 ]]; then git_t "$1" add "$2"; git_t "$1" commit -q -m wire; fi
  }
  ra_github() { # $1 = repo, $2 = fake owner/repo: origin looks like github, pushes land in a local bare
    local bare="$TMP/ra-bare-${2#*/}.git"
    git init -q --bare "$bare"
    git -C "$1" remote add origin "https://github.com/$2"
    git -C "$1" config "url.$bare.insteadOf" "https://github.com/$2"
    git_t "$1" push -q -u origin HEAD:main
  }
  ra_run() { # $1 = cwd, rest = upgrade args
    local cwd="$1"; shift
    ( cd "$cwd" && REMOTE_URL="$RA_SRC" HOOKS_TAG_SRC="$RA_SRC" GIT_CONFIG_GLOBAL="$RA_GCFG" \
      PATH="$RA_BIN:$PATH" bash "$INSTALL" --upgrade "$@" ) > "$TMP/out.log" 2>&1 < /dev/null
  }
  ra_log() { sed 's/^/    | /' "$TMP/out.log"; } # the log path is gone once CI ends
  ra_row() { grep -E "^  $1 +yes " "$TMP/out.log"; }
  ra_snap() { # every fixture's refs, status, configs and the bares' refs
    local d
    for d in "$RA_TREE"/*/ "$RA_TREE"/*/*/ "$TMP"/ra-bare-*.git; do
      [[ -d "$d" ]] || continue
      git -C "$d" for-each-ref 2>/dev/null; git -C "$d" status --porcelain 2>/dev/null
      cat "$d"/lefthook*.yml 2>/dev/null; git -C "$d" config --local -l 2>/dev/null
    done
  }

  ra_repo "$RA_TREE/main-open" lefthook.yml 1; ra_github "$RA_TREE/main-open" fake/open
  ra_repo "$RA_TREE/main-prot" lefthook.yml 1; ra_github "$RA_TREE/main-prot" fake/prot
  ra_repo "$RA_TREE/main-reject" lefthook.yml 1; ra_github "$RA_TREE/main-reject" fake/reject
  cat > "$TMP/ra-bare-reject.git/hooks/pre-receive" <<'EOF'
#!/bin/sh
while read -r o n r; do [ "$r" = refs/heads/main ] && { echo "protected branch hook declined"; exit 1; }; done; exit 0
EOF
  chmod +x "$TMP/ra-bare-reject.git/hooks/pre-receive"
  ra_repo "$RA_TREE/feature" lefthook.yml 1; git_t "$RA_TREE/feature" switch -q -c feat/x
  ra_repo "$RA_TREE/untracked" lefthook.yml 0
  ra_repo "$RA_TREE/dirty" lefthook.yml 1; echo "# local edit" >> "$RA_TREE/dirty/lefthook.yml"
  ra_repo "$RA_TREE/pinned" lefthook.yml 1; sed -i.bak 's/hooks-v0.1.0/hooks-v0.2.0/' "$RA_TREE/pinned/lefthook.yml"
  rm -f "$RA_TREE/pinned/lefthook.yml.bak"; git_t "$RA_TREE/pinned" commit -qam pin
  ra_repo "$RA_TREE/hookfail" lefthook.yml 0
  printf 'pre-commit:\n  commands:\n    typecheck:\n      run: flowkit-no-such-tool --noEmit\n' >> "$RA_TREE/hookfail/lefthook.yml"
  git_t "$RA_TREE/hookfail" add lefthook.yml; git_t "$RA_TREE/hookfail" commit -q -m wire
  git_t "$RA_TREE/hookfail" switch -q -c feat/y
  ra_repo "$RA_TREE/old" lefthook.yml 0
  git_t "$RA_TREE/old" add lefthook.yml
  GIT_COMMITTER_DATE="2020-01-01T00:00:00" git_t "$RA_TREE/old" commit -q -m old
  ra_repo "$RA_TREE/bare-unwired" none 0
  ra_repo "$RA_TREE/other-hooks" none 0; printf 'pre-commit:\n  commands: {}\n' > "$RA_TREE/other-hooks/lefthook.yml"
  ra_repo "$RA_TREE/_archive_/gone" lefthook.yml 1
  git -C "$RA_TREE/feature" worktree add -q "$RA_TREE/feature-wt" -b wt-branch 2>/dev/null
  # protected, but a branch named "chore" makes chore/pin-<tag> impossible to create
  ra_repo "$RA_TREE/brfail" lefthook.yml 1; ra_github "$RA_TREE/brfail" fake/brfail
  git_t "$RA_TREE/brfail" branch chore
  # remote refuses main and a post-commit hook dirties the config: reset --keep must fail
  ra_repo "$RA_TREE/resetfail" lefthook.yml 0
  printf 'post-commit:\n  commands:\n    dirty:\n      run: echo "# post" >> lefthook.yml\n' >> "$RA_TREE/resetfail/lefthook.yml"
  git_t "$RA_TREE/resetfail" add lefthook.yml; git_t "$RA_TREE/resetfail" commit -q -m wire
  ra_github "$RA_TREE/resetfail" fake/resetfail
  cp "$TMP/ra-bare-reject.git/hooks/pre-receive" "$TMP/ra-bare-resetfail.git/hooks/pre-receive"
  # the repo's own pre-push hook fails: it must run once, never again for the branch
  RA_COUNT="$TMP/ra-prepush.count"; : > "$RA_COUNT"
  ra_repo "$RA_TREE/prepush" lefthook.yml 0
  printf 'pre-push:\n  commands:\n    gate:\n      run: '"'"'echo run >> %s; echo "tsc: command not found"; exit 1'"'"'\n' "$RA_COUNT" >> "$RA_TREE/prepush/lefthook.yml"
  git_t "$RA_TREE/prepush" add lefthook.yml; git_t "$RA_TREE/prepush" commit -q -m wire
  ra_github "$RA_TREE/prepush" fake/prepush

  # workspaces: ws locks its root, ws2 does not; a stray .git/ with only hooks/ is no repo
  make_repo "$RA_TREE/ws"; printf 'pre-commit:\n  jobs:\n    - name: lock-root\n      run: exit 1\n' > "$RA_TREE/ws/lefthook.yml"
  make_repo "$RA_TREE/ws/inner"; mkdir -p "$RA_TREE/ws/stray/.git/hooks"
  make_repo "$RA_TREE/ws2"; make_repo "$RA_TREE/ws2/sub"
  make_repo "$RA_TREE/old-unwired"
  GIT_COMMITTER_DATE="2020-01-01T00:00:00" git_t "$RA_TREE/old-unwired" commit -q --amend --allow-empty -m old

  ra_before="$(ra_snap)"
  ra_run "$RA_TREE" --repin --all
  ra_miss=""
  for ra_pair in "main-open|commit+push" "main-prot|PR (protected)" "main-reject|commit+push" \
                 "feature|commit on feat/x" "untracked|untracked, local only" "dirty|skip: dirty" \
                 "pinned|already pinned" "hookfail|commit on feat/y" "old|commit only (no upstream)"; do
    ra_row "${ra_pair%%|*}" | grep -qF "${ra_pair#*|}" || ra_miss="$ra_miss ${ra_pair%%|*}"
  done
  if [[ -z "$ra_miss" && "$ra_before" == "$(ra_snap)" ]] \
     && grep -q "dry run, nothing changes" "$TMP/out.log" \
     && ! grep -q "pr create" "$RA_GHLOG"; then
    ok "repin --all dry run: one action per wired repo, nothing changed"
  else
    nope "repin --all dry run: wrong rows [$ra_miss] or state changed (see $TMP/out.log)"; ra_log
  fi
  if grep -q -- "^-- not wired: 5 repo(s), never touched. .*flowkit prompt hooks" "$TMP/out.log" \
     && ! grep -qE "bare-unwired|other-hooks|inner|stray|_archive_" "$TMP/out.log" \
     && grep -A4 -- "-- workspaces" "$TMP/out.log" | grep -qE "^  ws +1 +yes$" \
     && grep -A4 -- "-- workspaces" "$TMP/out.log" | grep -qE "^  ws2 +1 +no$" \
     && grep -q "^-- summary: .*; 5 not wired; 2 workspace(s)" "$TMP/out.log"; then
    ok "repin --all dry run: unwired repos counted and pointed at prompt hooks, workspaces apart, stray .git and _archive_ skipped"
  else
    nope "repin --all dry run: not-wired / workspaces sections wrong (see $TMP/out.log)"; ra_log
  fi

  pr_run() { # rest = prompt args
    ( cd "$RA_TREE" && REMOTE_URL="$RA_SRC" GIT_CONFIG_GLOBAL="$RA_GCFG" bash "$INSTALL" --prompt hooks "$@" ) > "$TMP/out.log" 2>&1 < /dev/null
  }
  pr_run "$RA_TREE" --active 30; pr_rc=$?
  if [[ "$pr_rc" == 0 ]] && grep -q "^-- prompt hooks: 4 repo(s) and 1 workspace root(s) .*(1 with no commit in the last 30 days left out)" "$TMP/out.log" \
     && grep -qE "^  other-hooks +[0-9-]+ +has its own lefthook config$" "$TMP/out.log" \
     && grep -qE "^  (bare-unwired|ws/inner|ws2/sub) " "$TMP/out.log" \
     && grep -A1 "^Workspace roots" "$TMP/out.log" | grep -qx "  ws2" \
     && ! grep -qE "main-open|old-unwired|stray|^  ws$" "$TMP/out.log" \
     && grep -q "flowkit hooks --verify" "$TMP/out.log" \
     && grep -qF "Done when \`flowkit prompt hooks $(cd "$RA_TREE" && pwd -P) --active 30\` lists none" "$TMP/out.log"; then
    ok "prompt hooks: lists unwired repos and unlocked workspace roots as an agent brief, wired and old ones left out"
  else
    nope "prompt hooks: wrong brief rc=$pr_rc (see $TMP/out.log)"; ra_log
  fi
  pr_run "$RA_TREE/main-open"; pr_rc=$?
  pr_out="$(cat "$TMP/out.log")"
  pr_run "$RA_TREE" --bogus
  if [[ "$pr_rc" == 0 && "$pr_out" == "-- prompt hooks: nothing left to wire under "* ]] && grep -q "unknown prompt option: --bogus" "$TMP/out.log"; then
    ok "prompt hooks: a wired repo has nothing left, an unknown flag is refused"
  else
    nope "prompt hooks: wired repo or flag handling wrong ($pr_out)"; ra_log
  fi

  ra_run "$RA_TREE" --repin --all --active 30
  if grep -A2 -- "-- inactive (no commit in the last 30 days)" "$TMP/out.log" | grep -q "old *hooks-v0.1.0 *2020-01-01" \
     && ! ra_row old >/dev/null; then
    ok "repin --all --active 30: the old repo moves to the inactive section"
  else
    nope "repin --all --active: inactive section wrong (see $TMP/out.log)"; ra_log
  fi

  ra_run "$RA_TREE" --repin --all --tag hooks-v9.9.9
  if grep -q "hooks-v9.9.9 is not a published hooks-v\* tag" "$TMP/out.log"; then
    ok "repin --all --tag: an unknown tag is refused"
  else
    nope "repin --all --tag: unknown tag accepted (see $TMP/out.log)"; ra_log
  fi

  ra_run "$RA_TREE" --repin --all --active 30 --apply; ra_rc=$?
  ra_pin() { sed -n 's/^[[:space:]]*ref:[[:space:]]*//p' "$RA_TREE/$1/lefthook.yml"; }
  ra_bad=""
  grep -q "  main-open: pushed to main" "$TMP/out.log" \
    && [[ "$(git -C "$TMP/ra-bare-open.git" log -1 --format=%s main)" == "chore: pin hooks to hooks-v0.2.0" ]] || ra_bad="$ra_bad main-open"
  grep -q "  main-prot: PR https://github.com/fake/prot/pull/1" "$TMP/out.log" \
    && git -C "$TMP/ra-bare-prot.git" rev-parse -q --verify refs/heads/chore/pin-hooks-v0.2.0 >/dev/null \
    && [[ "$(git -C "$RA_TREE/main-prot" symbolic-ref --short HEAD)" == main && "$(ra_pin main-prot)" == hooks-v0.1.0 ]] \
    || ra_bad="$ra_bad main-prot"
  grep -q "  main-reject: PR https://github.com/fake/reject/pull/1" "$TMP/out.log" \
    && [[ "$(git -C "$RA_TREE/main-reject" rev-parse main)" == "$(git -C "$TMP/ra-bare-reject.git" rev-parse main)" ]] \
    && [[ -z "$(git -C "$RA_TREE/main-reject" status --porcelain)" ]] || ra_bad="$ra_bad main-reject"
  grep -q "  feature: committed on feat/x (not pushed)" "$TMP/out.log" && [[ "$(ra_pin feature)" == hooks-v0.2.0 ]] || ra_bad="$ra_bad feature"
  grep -q "  untracked: repinned, untracked (no commit)" "$TMP/out.log" && [[ "$(ra_pin untracked)" == hooks-v0.2.0 ]] || ra_bad="$ra_bad untracked"
  [[ "$(ra_pin dirty)" == hooks-v0.1.0 && "$(ra_pin old)" == hooks-v0.1.0 ]] || ra_bad="$ra_bad dirty/old"
  grep -q "  hookfail: commit FAILED: .*not found" "$TMP/out.log" \
    && [[ "$(ra_pin hookfail)" == hooks-v0.1.0 && -z "$(git -C "$RA_TREE/hookfail" status --porcelain)" ]] || ra_bad="$ra_bad hookfail"
  ! grep -q "feature-wt" "$TMP/out.log" || ra_bad="$ra_bad worktree-listed"
  if [[ -z "$ra_bad" && "$ra_rc" == 1 ]] && grep -q "PRs opened:" "$TMP/out.log" \
     && grep -q "^-- failures" "$TMP/out.log" && grep -q "^-- summary: .*2 PR opened" "$TMP/out.log"; then
    ok "repin --all --apply: push, protected PR, rejected push to PR, branch commit, untracked, hook failure restored"
  else
    nope "repin --all --apply: wrong outcome for [$ra_bad] rc=$ra_rc (see $TMP/out.log)"; ra_log
  fi

  ra_bad=""
  grep -q "  brfail: FAILED: git switch: .*" "$TMP/out.log" \
    && [[ "$(git -C "$RA_TREE/brfail" symbolic-ref --short HEAD)" == main && -z "$(git -C "$RA_TREE/brfail" status --porcelain)" ]] \
    || ra_bad="$ra_bad brfail"
  grep -q "  resetfail: FAILED: git reset: " "$TMP/out.log" \
    && ! git -C "$TMP/ra-bare-resetfail.git" rev-parse -q --verify refs/heads/chore/pin-hooks-v0.2.0 >/dev/null \
    || ra_bad="$ra_bad resetfail"
  grep -q "  prepush: PR FAILED: tsc: command not found (commit kept on chore/pin-hooks-v0.2.0)" "$TMP/out.log" \
    && [[ "$(grep -c . "$RA_COUNT")" == 1 ]] \
    && [[ "$(git -C "$RA_TREE/prepush" rev-parse main)" == "$(git -C "$TMP/ra-bare-prepush.git" rev-parse main)" ]] \
    && git -C "$RA_TREE/prepush" rev-parse -q --verify chore/pin-hooks-v0.2.0 >/dev/null || ra_bad="$ra_bad prepush"
  if [[ -z "$ra_bad" ]]; then
    ok "repin --all --apply: branch-create failure leaves main clean, reset failure is FAILED, a failing pre-push hook runs once"
  else
    nope "repin --all --apply: failure paths wrong for [$ra_bad] (see $TMP/out.log, count $(grep -c . "$RA_COUNT"))"; ra_log
  fi

  ( cd "$RA_TREE/feature" && REMOTE_URL="$RA_SRC" bash "$INSTALL" --upgrade --all ) > "$TMP/out.log" 2>&1
  ra_rc=$?
  ( cd "$RA_TREE" && REMOTE_URL="$RA_SRC" bash "$INSTALL" --upgrade --apply ) >> "$TMP/out.log" 2>&1
  if [[ "$ra_rc" == 1 && "$?" == 1 ]] && [[ "$(grep -c "go with --repin" "$TMP/out.log")" == 2 ]]; then
    ok "repin --all: --all without --repin and --apply without --all are usage errors"
  else
    nope "repin --all: flag misuse not refused (see $TMP/out.log)"; ra_log
  fi
else
  echo "· lefthook/gitleaks not installed -- repin --all fixtures skipped (non-fatal)"
fi
