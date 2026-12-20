# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/REPO_DIR/WRAPPER come from 00-helpers.sh via the runner
# ── ship-config wrapper fixtures + gitleaks config + nudge/commit-msg blocks ─

run_wrapper() { # $1 = fixture repo dir, $2 = pushed files, shell-quoted like lefthook passes them
  local dir="$1"
  eval "set -- $2"
  ( cd "$dir" && sh "$WRAPPER" "$@" ) > "$TMP/out.log" 2> "$TMP/err.log" < /dev/null
}

if [[ -f "$WRAPPER" ]]; then
  # fixture A: valid "## preship config" block -- commands must be extracted and run
  MARKER="$TMP/marker.txt"
  export MARKER
  make_fixture "$TMP/fix-valid" <<EOF
# Test repo

## preship config

\`\`\`yaml
lint: echo LINT-OK >> "\$MARKER"
typecheck: echo TYPECHECK-OK >> "\$MARKER"
loc_limit: 500
\`\`\`

## another section
EOF
  : > "$MARKER"
  if run_wrapper "$TMP/fix-valid" "src/app.ts src/lib.ts"; then
    if grep -q "LINT-OK" "$MARKER" && grep -q "TYPECHECK-OK" "$MARKER"; then
      ok "fixture A: preship config parsed, lint + typecheck executed, exit 0"
    else
      nope "fixture A: exit 0 but commands did not run (marker: $(cat "$MARKER"))"
    fi
  else
    nope "fixture A: wrapper exited non-zero on a valid ship config"
  fi

  # fixture A2: failing lint must block the push (exit 1), under the LEGACY
  # "## ship config" heading: repos wired before the rename keep their gate
  make_fixture "$TMP/fix-failing" <<'EOF'
# Test repo

## ship config

```yaml
lint: false
```
EOF
  if run_wrapper "$TMP/fix-failing" "src/app.ts"; then
    nope "fixture A2: failing lint did NOT block (expected exit 1)"
  else
    ok "fixture A2: failing lint blocks the push (exit 1, legacy heading)"
  fi

  # fixture B: no ship config block -- fail-soft, loud warning, exit 0
  make_fixture "$TMP/fix-none" <<'EOF'
# Test repo -- no ship config here
EOF
  if run_wrapper "$TMP/fix-none" "src/app.ts"; then
    if grep -q "no preship config block" "$TMP/err.log"; then
      ok "fixture B: no block → fail-soft warning + exit 0"
    else
      nope "fixture B: exit 0 but the loud warning is missing"
    fi
  else
    nope "fixture B: wrapper blocked a repo without ship config (must fail-soft)"
  fi

  # skip: docs-only push never runs lint
  if run_wrapper "$TMP/fix-failing" "README.md docs/GUIDE.md"; then
    ok "skip: docs-only push exits 0 without running lint"
  else
    nope "skip: docs-only push should exit 0"
  fi
  if run_wrapper "$TMP/fix-failing" "lefthook.yml .gitleaks-baseline.json README.md"; then
    ok "skip: a push of hooks config and docs only (a repin) exits 0 without running lint"
  else
    nope "skip: hooks-config-only push should exit 0"
  fi
  if ! run_wrapper "$TMP/fix-failing" "lefthook.yml src/app.ts"; then
    ok "gate: hooks config plus code still runs lint"
  else
    nope "gate: hooks config plus code skipped lint"
  fi

  # skip: empty push (branch deletion / tag move) is a total skip
  if run_wrapper "$TMP/fix-failing" ""; then
    ok "skip: empty push_files (deletion/tag move) exits 0"
  else
    nope "skip: empty push_files should exit 0"
  fi

  # lefthook substitutes {push_files} PRE-QUOTED per file -- the real
  # form must parse clean (no "command not found", no "unbound variable")
  # and filenames with spaces must survive
  if run_wrapper "$TMP/fix-valid" "\"src/app.ts\" \".gitleaks-baseline.json\" \"con espacio.md\"" \
     && ! grep -q "command not found" "$TMP/err.log" \
     && ! grep -q "unbound variable" "$TMP/err.log"; then
    ok "real lefthook substitution (pre-quoted list + spaced filename): clean parse, no noise"
  else
    nope "pre-quoted push_files must parse positionally without noise (see $TMP/err.log)"
  fi
  # deps never installed: a 127 from the typecheck names the install command from
  # the lockfile, and the push still fails (a missing tool is not a pass)
  make_fixture "$TMP/fix-nodeps" <<'CFG'
## preship config

```yaml
typecheck: tsc --noEmit
```
CFG
  echo '{}' > "$TMP/fix-nodeps/package.json"; echo '{}' > "$TMP/fix-nodeps/package-lock.json"
  NODEPS_PATH="$(stub_missing tsc):$PATH"
  if PATH="$NODEPS_PATH" run_wrapper "$TMP/fix-nodeps" "src/app.ts"; then
    nope "deps hint: a typecheck that exits 127 must still block the push"
  elif grep -qF "dependencies not installed (package.json, no node_modules): run \`npm ci\`, then push again" "$TMP/err.log" \
       && grep -q "pre-push FAILED" "$TMP/err.log"; then
    ok "deps hint: tsc 127 + package-lock.json, no node_modules -> 'run npm ci' and exit 1"
  else
    nope "deps hint: install line missing (see $TMP/err.log)"
  fi
  rm "$TMP/fix-nodeps/package-lock.json"; : > "$TMP/fix-nodeps/pnpm-lock.yaml"
  PATH="$NODEPS_PATH" run_wrapper "$TMP/fix-nodeps" "src/app.ts" || true
  if grep -qF "run \`pnpm install --frozen-lockfile\`" "$TMP/err.log"; then
    ok "deps hint: pnpm-lock.yaml picks pnpm install --frozen-lockfile"
  else
    nope "deps hint: pnpm lockfile not mapped (see $TMP/err.log)"
  fi
  mkdir "$TMP/fix-nodeps/node_modules"
  if ! PATH="$NODEPS_PATH" run_wrapper "$TMP/fix-nodeps" "src/app.ts" \
     && ! grep -q "dependencies not installed" "$TMP/err.log"; then
    ok "deps hint: node_modules present -> no install hint, still exit 1"
  else
    nope "deps hint: wrong hint or exit with node_modules present (see $TMP/err.log)"
  fi

  # one lockfile table (fk_install_cmd) for the hint and the CI setup; Berry is --immutable
  INST="$TMP/fix-install"; mkdir -p "$INST"; echo '{}' > "$INST/package.json"; : > "$INST/yarn.lock"
  inst_classic="$(sh -c '. "$1/common.sh"; fk_install_cmd "$2"' _ "$HOOKS/lib" "$INST")"
  # a fresh worktree has no node_modules: point at the main checkout's when the lockfile matches
  WT_MAIN="$TMP/wt-main"; make_repo "$WT_MAIN"
  echo '{}' > "$WT_MAIN/package.json"; echo '{"v":1}' > "$WT_MAIN/package-lock.json"
  git -C "$WT_MAIN" add package.json package-lock.json
  git -C "$WT_MAIN" -c user.email=t@t.t -c user.name=t commit -q -m deps
  mkdir "$WT_MAIN/node_modules"; git -C "$WT_MAIN" worktree add -q "$TMP/wt-linked" 2>/dev/null
  # shellcheck source=/dev/null
  wt_of() { ( . "$HOOKS/lib/common.sh"; fk_main_checkout_deps "$1" ) 2>/dev/null; }
  wt_same="$(wt_of "$TMP/wt-linked")"; wt_main="$(wt_of "$WT_MAIN")"
  echo '{"v":2}' > "$TMP/wt-linked/package-lock.json"; wt_diff="$(wt_of "$TMP/wt-linked")"
  if [[ "$wt_same" == "$(cd "$WT_MAIN" && pwd -P)" && -z "$wt_main" && -z "$wt_diff" ]]; then
    ok "deps hint: a linked worktree with the main checkout's lockfile is pointed at its node_modules"
  else
    nope "deps hint: worktree reuse wrong (same='$wt_same' main='$wt_main' diff='$wt_diff')"
  fi

  # shellcheck disable=SC1091  # both libs are shellchecked as their own input
  ci_cmd_of() { ( . "$HOOKS/lib/common.sh"; . "$REPO_DIR/scripts/lib/ci.sh"; ci_setup_cmd "$1" ); }
  ci_classic="$(ci_cmd_of "$INST")"
  : > "$INST/.yarnrc.yml"
  inst_berry="$(sh -c '. "$1/common.sh"; fk_install_cmd "$2"' _ "$HOOKS/lib" "$INST")"
  ci_berry="$(ci_cmd_of "$INST")"
  if [[ "$inst_classic" == "yarn install --frozen-lockfile" && "$inst_berry" == "yarn install --immutable" \
        && "$ci_classic" == "corepack enable && yarn install --frozen-lockfile" \
        && "$ci_berry" == "corepack enable && yarn install --immutable" ]]; then
    ok "install table: yarn classic --frozen-lockfile, Berry (.yarnrc.yml) --immutable, CI setup reads the same table"
  else
    nope "install table: got '$inst_classic' / '$inst_berry' / CI '$ci_classic' / '$ci_berry'"
  fi
fi

# ── gitleaks config sanity (only when gitleaks is available) ────────────────
if command -v gitleaks >/dev/null 2>&1; then
  GLDIR="$TMP/gl-fixture"
  mkdir -p "$GLDIR"
  git -C "$GLDIR" init -q
  # positive: custom rules must fire (fixture strings assembled at runtime so
  # this source file itself never carries a secret-shaped literal)
  {
    printf 'token = "dpat_%s"\n' "$(printf 'a%.0s' {1..64})"
    printf 'ITERIS_SYNC_%s=supersecretvalue123\n' "TOKEN"
  } > "$GLDIR/leaky.txt"
  if gitleaks dir "$GLDIR" --config "$REPO_DIR/hooks/.gitleaks.toml" \
      --no-banner --redact >/dev/null 2>&1; then
    nope "gitleaks: custom rules did NOT flag known-bad fixtures"
  else
    ok "gitleaks: custom rules flag dpat_/ITERIS_SYNC_TOKEN fixtures"
  fi
  # negative: documented placeholder must be allowlisted
  rm -f "$GLDIR/leaky.txt"
  printf 'Use your token: dpat_<your-token-here>\n' > "$GLDIR/README-example.txt"
  if gitleaks dir "$GLDIR" --config "$REPO_DIR/hooks/.gitleaks.toml" \
      --no-banner --redact >/dev/null 2>&1; then
    ok "gitleaks: placeholder examples pass the allowlist"
  else
    nope "gitleaks: placeholder example was flagged (allowlist broken)"
  fi
else
  echo "· gitleaks not installed -- config fixtures skipped (non-fatal)"
fi

# ── docs-nudge + commit-msg attribution-strip blocks ────────────────────────
run_block() { # $1 = script, $2 = fixture dir, $3 = pushed files
  local script="$1" dir="$2"
  eval "set -- $3"
  ( cd "$dir" && sh "$script" "$@" ) > "$TMP/out.log" 2> "$TMP/err.log"
}

NUDGE="$NUDGE_SH"
if [[ -f "$NUDGE" ]]; then
  mkdir -p "$TMP/nudge-fix"
  if run_block "$NUDGE" "$TMP/nudge-fix" "src/app.ts convex/schema.ts" \
     && grep -q "no docs touched" "$TMP/err.log"; then
    ok "docs-nudge: code-only push prints the reminder, exit 0"
  else
    nope "docs-nudge: code-only push should warn and exit 0"
  fi
  if run_block "$NUDGE" "$TMP/nudge-fix" "src/app.ts docs/GUIDE.md" \
     && ! grep -q "no docs touched" "$TMP/err.log"; then
    ok "docs-nudge: push touching .md stays silent"
  else
    nope "docs-nudge: push with docs should not warn"
  fi
  if run_block "$NUDGE" "$TMP/nudge-fix" "notes.txt Makefile" \
     && ! grep -q "no docs touched" "$TMP/err.log"; then
    ok "docs-nudge: non-code push stays silent"
  else
    nope "docs-nudge: non-code push should not warn"
  fi
else
  nope "pre-push docs-nudge block not found among extracted blocks"
fi

CMSG="$CMSG_SH"
run_cmsg() { # $1 = commit message file
  sh "$CMSG" "$1" > "$TMP/out.log" 2> "$TMP/err.log"
}
if [[ -f "$CMSG" ]]; then

  # agent trailers stripped, human co-author and body preserved
  cat > "$TMP/msg-agent.txt" <<'EOF'
feat: add thing

Body line stays.

Co-authored-by: Jane Dev <jane@example.com>
Co-Authored-By: Claude <noreply@anthropic.com>
🤖 Generated with [Claude Code](https://claude.com/claude-code)
EOF
  if run_cmsg "$TMP/msg-agent.txt" \
     && ! grep -qi 'claude' "$TMP/msg-agent.txt" \
     && ! grep -q '🤖' "$TMP/msg-agent.txt" \
     && grep -q 'feat: add thing' "$TMP/msg-agent.txt" \
     && grep -q 'Jane Dev' "$TMP/msg-agent.txt" \
     && [[ "$(tail -1 "$TMP/msg-agent.txt")" == *"Jane Dev"* ]]; then
    ok "commit-msg: agent trailers stripped, human content intact, no trailing blanks"
  else
    nope "commit-msg: strip failed (result: $(cat "$TMP/msg-agent.txt"))"
  fi

  # other agents and a human whose surname contains an agent name
  printf 'fix: y\n\nCo-authored-by: Codex <a@b.c>\nCo-authored-by: Agy <a@b.c>\nCo-authored-by: Gemini CLI <a@b.c>\nCo-authored-by: Kwame Agyei <k@b.c>\nCo-authored-by: Claudette Roy <c@b.c>\n' > "$TMP/msg-more.txt"
  if run_cmsg "$TMP/msg-more.txt" && ! grep -qiE 'codex|<a@b.c>' "$TMP/msg-more.txt" \
     && grep -q 'Kwame Agyei' "$TMP/msg-more.txt" && grep -q 'Claudette Roy' "$TMP/msg-more.txt"; then
    ok "commit-msg: Codex, Agy and Gemini stripped, whole-word match keeps Agyei and Claudette"
  else
    nope "commit-msg: agent names or word boundary wrong (result: $(cat "$TMP/msg-more.txt"))"
  fi

  # normal message untouched
  printf 'fix: plain message\n\nNothing to strip here.\n' > "$TMP/msg-clean.txt"
  cp "$TMP/msg-clean.txt" "$TMP/msg-clean.orig"
  if run_cmsg "$TMP/msg-clean.txt" && cmp -s "$TMP/msg-clean.txt" "$TMP/msg-clean.orig"; then
    ok "commit-msg: clean message passes byte-identical"
  else
    nope "commit-msg: clean message was modified"
  fi

  # message that is ONLY attribution: keep original rather than empty it
  printf 'Co-authored-by: Claude <noreply@anthropic.com>\n' > "$TMP/msg-only.txt"
  cp "$TMP/msg-only.txt" "$TMP/msg-only.orig"
  if run_cmsg "$TMP/msg-only.txt" && cmp -s "$TMP/msg-only.txt" "$TMP/msg-only.orig"; then
    ok "commit-msg: all-attribution message kept (never emptied)"
  else
    nope "commit-msg: all-attribution message was emptied or altered"
  fi
else
  nope "commit-msg attribution-strip block not found among extracted blocks"
fi
