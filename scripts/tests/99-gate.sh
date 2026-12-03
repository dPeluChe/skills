# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/REPO_DIR come from 00-helpers.sh via the runner
# ── flowkit gate + the pre-push scan of every pushed commit: the layer for
#    pushes where git hooks do not run (/ship watch, CI, GUI clients) ─────────

GATE="$REPO_DIR/scripts/gate.sh"
if command -v gitleaks >/dev/null 2>&1; then
  GT="$TMP/gate-repo"
  make_repo "$GT"
  git -C "$GT" branch -M main
  git -C "$GT" update-ref refs/remotes/origin/main HEAD
  base_sha="$(git -C "$GT" rev-parse HEAD)"
  # shellcheck disable=SC2016  # literal markdown fence
  printf '# t\n\n## preship config\n\n```yaml\nlint: echo linted # why\ntypecheck: false\n```\n' > "$GT/CLAUDE.md"
  git -C "$GT" add CLAUDE.md
  git -C "$GT" -c user.email=t@t.t -c user.name=t commit -qm config
  clean_sha="$(git -C "$GT" rev-parse HEAD)"

  ( bash "$GATE" "$GT" ) > "$TMP/gate1.log" 2>&1; rc=$?
  if [[ "$rc" -eq 1 ]] && grep -q '^ok secrets' "$TMP/gate1.log" \
     && grep -q '^ok lint: echo linted$' "$TMP/gate1.log" && grep -q '^x typecheck: false' "$TMP/gate1.log"; then
    ok "gate: clean range passes secrets, runs lint (comment stripped), a failing typecheck fails the gate"
  else
    nope "gate: wrong verdicts on a clean range (rc=$rc, see $TMP/gate1.log)"
  fi

  # a commit made with hooks OFF, as the /ship watch does
  # GitHub PAT shape: caught by gitleaks' default rules, so no central config needed
  printf 'token = "%s%s"\n' "ghp_" "R8kLmN2pQ7sT4vW9xY3zA6bC1dE5fG0hJ2kM" > "$GT/a.cfg"
  git -C "$GT" add a.cfg
  git -C "$GT" -c core.hooksPath=/dev/null -c user.email=t@t.t -c user.name=t commit -qm leak
  leak_sha="$(git -C "$GT" rev-parse HEAD)"

  ( bash "$GATE" --secrets-only "$GT" ) > "$TMP/gate2.log" 2>&1; rc=$?
  if [[ "$rc" -eq 1 ]] && grep -q '^x secrets' "$TMP/gate2.log" && grep -q 'File: *a.cfg' "$TMP/gate2.log"; then
    ok "gate: a secret committed with hooks off is caught in the range, file named"
  else
    nope "gate: secret in the range not caught (rc=$rc, see $TMP/gate2.log)"
  fi
  # docs/ is scanned too: the central allowlist covers placeholders, not the folder
  mkdir -p "$GT/docs"
  printf 'aws_access_key_id = %s%s\n' "AKIA" "Q3RZ7PLMN2XKV5TW" > "$GT/docs/runbook.md"
  git -C "$GT" add docs/runbook.md
  git -C "$GT" -c core.hooksPath=/dev/null -c user.email=t@t.t -c user.name=t commit -qm docs-leak
  ( bash "$GATE" --secrets-only "$GT" ) > "$TMP/gate2d.log" 2>&1; rc=$?
  if [[ "$rc" -eq 1 ]] && grep -q 'File: *docs/runbook.md' "$TMP/gate2d.log"; then
    ok "gate: a real-shaped key in docs/ is caught (no folder-wide allowlist)"
  else
    nope "gate: key in docs/ not caught (rc=$rc, see $TMP/gate2d.log)"
  fi
  git -C "$GT" reset -q HEAD~1 2>/dev/null; rm -rf "$GT/docs"

  if [[ -f "$PP_HOOK" ]]; then
    z=0000000000000000000000000000000000000000
    ( cd "$GT" && printf 'refs/heads/main %s refs/heads/main %s\n' "$leak_sha" "$base_sha" | sh "$PP_HOOK" ) \
      > "$TMP/pp1.log" 2>&1; rc_leak=$?
    ( cd "$GT" && printf 'refs/heads/main %s refs/heads/main %s\n' "$clean_sha" "$base_sha" | sh "$PP_HOOK" ) \
      > "$TMP/pp2.log" 2>&1; rc_clean=$?
    ( cd "$GT" && printf '(delete) %s refs/heads/old %s\n' "$z" "$leak_sha" | sh "$PP_HOOK" ) \
      > "$TMP/pp3.log" 2>&1; rc_del=$?
    git -C "$GT" checkout -q -b feature
    ( cd "$GT" && printf 'refs/heads/feature %s refs/heads/feature %s\n' "$leak_sha" "$z" | sh "$PP_HOOK" ) \
      > "$TMP/pp4.log" 2>&1; rc_new=$?
    if [[ "$rc_leak" -ne 0 && "$rc_clean" -eq 0 && "$rc_del" -eq 0 && "$rc_new" -ne 0 ]]; then
      ok "pre-push gitleaks-pushed: blocks a leaked commit (existing + new branch), passes clean, ignores deletions"
    else
      nope "pre-push gitleaks-pushed: leak=$rc_leak clean=$rc_clean delete=$rc_del new-branch=$rc_new (see $TMP/pp*.log)"
    fi
  else
    nope "pre-push gitleaks-pushed block not found in lefthook-base.yml"
  fi
fi

# ── end to end through a real remote: scripts resolve from the remote clone,
# {push_files} reaches the gate as args, lint from the config runs
if command -v lefthook >/dev/null 2>&1; then
  E2E="$TMP/e2e"; E2EB="$TMP/e2e-bare.git"
  make_repo "$E2E"
  git init -q --bare "$E2EB"
  git -C "$E2E" remote add origin "$E2EB"
  git -C "$E2E" push -q origin HEAD:refs/heads/main 2>/dev/null
  printf 'remotes:\n  - git_url: %s\n    ref: main\n    configs:\n      - hooks/lefthook-base.yml\n' "$REMOTE_URL" > "$E2E/lefthook.yml"
  # shellcheck disable=SC2016
  printf '## preship config\n\n```yaml\nlint: printf "%%s\\n" "$PWD" > lint-ran.txt\n```\n' > "$E2E/CLAUDE.md"
  echo 'x' > "$E2E/app.ts"
  git -C "$E2E" add -A && git -C "$E2E" -c user.email=t@t.t -c user.name=t -c core.hooksPath=/dev/null commit -q -m e2e
  git -C "$E2E" config core.hooksPath "$E2E/.git/hooks"
  ( cd "$E2E" && lefthook install --force ) > "$TMP/e2e-install.log" 2>&1
  if ( cd "$E2E" && git push -q origin HEAD:refs/heads/main ) > "$TMP/e2e-push.log" 2>&1 \
     && [ -f "$E2E/lint-ran.txt" ] && grep -q 'lint:' "$TMP/e2e-push.log"; then
    ok "e2e: a real push runs the remote-served gate with the pushed files (lint ran)"
  else
    nope "e2e: remote-served pre-push did not run the lint (see $TMP/e2e-push.log)"
  fi
fi

# ── #175: under --base (CI on a PR) the gate's config comes from the base, so a PR
# cannot lower its own gate; a repo-local .gitleaks.toml adds to the central rules
if command -v gitleaks >/dev/null 2>&1; then
  GB="$TMP/gate-base"
  make_repo "$GB"
  git -C "$GB" branch -M main
  # shellcheck disable=SC2016  # literal markdown fence
  printf '# t\n\n## preship config\n\n```yaml\nlint: echo base-lint\nchecks:\n  - echo c1\n```\n' > "$GB/CLAUDE.md"
  git_t "$GB" add CLAUDE.md && git_t "$GB" commit -qm config
  gb_base="$(git -C "$GB" rev-parse HEAD)"
  gb_gate() { ( bash "$GATE" --base "$gb_base" --range "$gb_base..HEAD" "$GB" ) > "$TMP/$1.log" 2>&1; }

  git -C "$GB" checkout -q -b untouched
  echo x > "$GB/app.txt"; git_t "$GB" add app.txt && git_t "$GB" commit -qm app
  gb_gate gb1; rc=$?
  if [[ "$rc" -eq 0 ]] && grep -q '^ok lint: echo base-lint$' "$TMP/gb1.log" && ! grep -q 'config:' "$TMP/gb1.log"; then
    ok "gate --base: a PR that leaves the config alone passes as today"
  else
    nope "gate --base: untouched config should pass quietly (rc=$rc, see $TMP/gb1.log)"
  fi

  git -C "$GB" checkout -q -b lowered "$gb_base"
  sed -i.bak 's/^lint: .*/lint: true/' "$GB/CLAUDE.md" && rm -f "$GB/CLAUDE.md.bak"
  git_t "$GB" commit -qam lower
  gb_gate gb2; rc=$?
  ( bash "$GATE" --range "$gb_base..HEAD" "$GB" ) > "$TMP/gb2-local.log" 2>&1; rc_local=$?
  if [[ "$rc" -eq 1 ]] && grep -q '^x config: this change edits or drops' "$TMP/gb2.log" \
     && grep -q 'base: *lint: echo base-lint' "$TMP/gb2.log" && grep -q '^ok lint: echo base-lint$' "$TMP/gb2.log" \
     && [[ "$rc_local" -eq 0 ]] && grep -q '^ok lint: true$' "$TMP/gb2-local.log"; then
    ok "gate --base: a PR that sets lint: true fails, the base lint ran; a local run keeps the tree's config"
  else
    nope "gate --base: lowered lint not caught (rc=$rc local=$rc_local, see $TMP/gb2.log)"
  fi

  git -C "$GB" checkout -q -b added "$gb_base"
  printf '  - echo c2\n' > "$TMP/gb-c2"
  sed -i.bak "/  - echo c1/r $TMP/gb-c2" "$GB/CLAUDE.md" && rm -f "$GB/CLAUDE.md.bak"
  git_t "$GB" commit -qam add-check
  gb_gate gb3; rc=$?
  if [[ "$rc" -eq 0 ]] && grep -q '^ok check: echo c2$' "$TMP/gb3.log" && grep -q '^- config: this change only adds' "$TMP/gb3.log"; then
    ok "gate --base: a PR that only adds a check passes and runs it"
  else
    nope "gate --base: added check mishandled (rc=$rc, see $TMP/gb3.log)"
  fi

  # the PR grandfathers its own leak in .gitleaks-baseline.json: only the base's baseline counts
  git -C "$GB" checkout -q -b grandfather "$gb_base"
  printf 'token = "dpat_%s"\n' "$(printf '0123456789abcdef%.0s' 1 2 3 4)" > "$GB/leak.cfg"
  git_t "$GB" add leak.cfg && git_t "$GB" commit -qm leak
  ( cd "$GB" && gitleaks git --config "$REPO_DIR/hooks/.gitleaks.toml" --report-path .gitleaks-baseline.json \
      --report-format json --exit-code 0 --log-opts="$gb_base..HEAD" >/dev/null 2>&1 )
  git_t "$GB" add .gitleaks-baseline.json && git_t "$GB" commit -qm baseline
  ( bash "$GATE" --secrets-only --range "$gb_base..HEAD" "$GB" ) > "$TMP/gb4-local.log" 2>&1; rc_local=$?
  ( bash "$GATE" --secrets-only --base "$gb_base" --range "$gb_base..HEAD" "$GB" ) > "$TMP/gb4.log" 2>&1; rc=$?
  if [[ "$rc_local" -eq 0 && "$rc" -eq 1 ]] && grep -q 'RuleID: *dpeluche-dpat' "$TMP/gb4.log"; then
    ok "gate --base: a leak the PR adds to its own baseline is still caught (base baseline only)"
  else
    nope "gate --base: PR-side baseline hid the leak (rc=$rc local=$rc_local, see $TMP/gb4.log)"
  fi

  # a local config that allowlists everything does not mute a central-only rule
  GL="$TMP/gate-local-cfg"
  make_repo "$GL"
  git -C "$GL" branch -M main
  git -C "$GL" update-ref refs/remotes/origin/main HEAD
  printf "[extend]\nuseDefault = true\n\n[allowlist]\npaths = ['''.*''']\nregexes = ['''.*''']\n" > "$GL/.gitleaks.toml"
  printf 'token = "dpat_%s"\n' "$(printf '0123456789abcdef%.0s' 1 2 3 4)" > "$GL/leak.cfg"
  git_t "$GL" add -A && git_t "$GL" commit -qm leak
  ( bash "$GATE" --secrets-only "$GL" ) > "$TMP/gl1.log" 2>&1; rc=$?
  git -C "$GL" rm -q --cached leak.cfg; git -C "$GL" add leak.cfg
  printf 'other = "dpat_%s"\n' "$(printf 'fedcba9876543210%.0s' 1 2 3 4)" > "$GL/new.cfg"
  git -C "$GL" add new.cfg
  ( cd "$GL" && sh "$REPO_DIR/.lefthook/pre-commit/gitleaks-staged.sh" ) > "$TMP/gl2.log" 2>&1; rc_hook=$?
  if [[ "$rc" -eq 1 ]] && grep -q 'RuleID: *dpeluche-dpat' "$TMP/gl1.log" && [[ "$rc_hook" -ne 0 ]]; then
    ok "gitleaks: a repo-local allowlist-everything config does not silence a central rule (gate + pre-commit)"
  else
    nope "gitleaks: local allowlist muted the central rules (gate rc=$rc hook rc=$rc_hook, see $TMP/gl1.log $TMP/gl2.log)"
  fi
fi
