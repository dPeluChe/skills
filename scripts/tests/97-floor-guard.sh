# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/INSTALL/FLOWKIT come from 00-helpers.sh via the runner
# ── floor-guard: a branch must not quietly lower the bar ──
# Diff vs the default branch: suppressions, any, skipped/deleted tests, lost
# assertions, lowered thresholds, weakened lint rules, softened CI, edited or
# dropped ship-config gate entries. Exit 0/1/2.

if "$FLOWKIT" help 2>&1 | grep -q "floor-guard"; then
  ok "flowkit help: floor-guard subcommand listed"
else
  nope "flowkit help: floor-guard not listed"
fi

fg_commit() { git -C "$1" add -A && git -C "$1" -c user.email=t@t.t -c user.name=t commit -q -m "$2"; }

FG="$TMP/fg-repo"
mkdir -p "$FG/src" "$FG/tests" "$FG/.github/workflows"
git -C "$FG" init -q -b main
cat > "$FG/src/a.ts" <<'EOF'
export const a = (n: number) => n + 1;
EOF
cat > "$FG/tests/a.test.ts" <<'EOF'
test("a", () => {
  expect(a(1)).toBe(2);
  expect(a(2)).toBe(3);
  expect(a(3)).toBe(4);
  expect(a(4)).toBe(5);
});
EOF
echo 'test("b", () => { expect(1).toBe(1); });' > "$FG/tests/b.test.ts"
cat > "$FG/eslint.config.js" <<'EOF'
export default [{ rules: {
  "no-console": "error",
} }];
EOF
cat > "$FG/vitest.config.ts" <<'EOF'
export default { test: { coverage: { thresholds: {
  lines: 80,
} } } };
EOF
cat > "$FG/.github/workflows/ci.yml" <<'EOF'
jobs:
  test:
    steps:
      - run: npm test
EOF
fg_commit "$FG" base
git -C "$FG" checkout -q -b feat

# the branch lowers the bar every way it can
cat > "$FG/src/a.ts" <<'EOF'
// eslint-disable-next-line no-console
export const a = (n: any) => n + 1;
// eslint-disable-next-line no-alert -- legacy widget, removed with the v2 form
export const b = (x: unknown) => x as any;
EOF
cat > "$FG/tests/a.test.ts" <<'EOF'
test.skip("a", () => {
  expect(a(1)).toBe(2);
});
EOF
git -C "$FG" rm -q tests/b.test.ts
sed -i.bak 's/"no-console": "error"/"no-console": "off"/' "$FG/eslint.config.js" && rm -f "$FG/eslint.config.js.bak"
sed -i.bak 's/lines: 80/lines: 70/' "$FG/vitest.config.ts" && rm -f "$FG/vitest.config.ts.bak"
printf '        continue-on-error: true\n' >> "$FG/.github/workflows/ci.yml"

"$FLOWKIT" floor-guard "$FG" > "$TMP/fg1.log" 2>&1; rc=$?
miss="$(missing_lines "$TMP/fg1.log" \
  "suppression" "src/a.ts:1" "suppression-reasoned" "any" "test-skipped" "tests/a.test.ts:1" \
  "assertions-lost" "test-deleted" "tests/b.test.ts" "rule-weakened" "threshold" "(was 80)" \
  "gate-softened" "FLOOR:")"
if [[ "$rc" -eq 1 && -z "$miss" ]]; then
  ok "floor-guard: every lowered-bar kind reported with file:line, exit 1"
else
  nope "floor-guard: rc=$rc, missing:$miss (see $TMP/fg1.log)"
fi

# a dated exception with a reason covers its finding; an expired one does not
cat > "$FG/.floor-guard-allow" <<'EOF'
# glob kind until reason
tests/b.test.ts test-deleted 2999-01-01 merged into a.test.ts
vitest.config.ts threshold 2000-01-01 expired long ago
EOF
"$FLOWKIT" floor-guard "$FG" > "$TMP/fg2.log" 2>&1
if ! grep -q "test-deleted" "$TMP/fg2.log" \
   && grep -q "threshold" "$TMP/fg2.log" \
   && grep -q "1 finding(s) covered" "$TMP/fg2.log"; then
  ok "floor-guard: unexpired allow entry covers its finding; expired entry ignored"
else
  nope "floor-guard: allow-file handling wrong (see $TMP/fg2.log)"
fi

# a branch that raises or keeps the bar is clean; reasoned suppressions are listed, not counted
FG3="$TMP/fg-clean"
mkdir -p "$FG3/src"
git -C "$FG3" init -q -b main
echo 'export const x = 1;' > "$FG3/src/x.ts"
fg_commit "$FG3" base
git -C "$FG3" checkout -q -b feat
printf '%s\n' 'export const y = 2;' '// eslint-disable-next-line no-bitwise -- hash mixing needs it' 'export const z = 3 | 0;' >> "$FG3/src/x.ts"
"$FLOWKIT" floor-guard "$FG3" > "$TMP/fg3.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q "^ok floor-guard" "$TMP/fg3.log" && grep -q "1 reasoned" "$TMP/fg3.log" && ! grep -q "(0 reasoned" "$TMP/fg1.log"; then
  ok "floor-guard: clean branch exits 0; reasoned suppression listed for review"
else
  nope "floor-guard: clean branch should exit 0 (rc=$rc, see $TMP/fg3.log)"
fi

# no default branch to compare with -> exit 2 and say how to fix it
FG4="$TMP/fg-nobase"
make_repo "$FG4"
git -C "$FG4" branch -m solo
"$FLOWKIT" floor-guard "$FG4" > "$TMP/fg4.log" 2>&1; rc=$?
if [[ "$rc" -eq 2 ]] && grep -q -- "--base" "$TMP/fg4.log"; then
  ok "floor-guard: no default branch -> exit 2 naming --base"
else
  nope "floor-guard: no-base case wrong (rc=$rc, see $TMP/fg4.log)"
fi

# review round 1: no noise from ports, prod .skip(), docs; real misses now caught
FG5="$TMP/fg-review"
mkdir -p "$FG5/src" "$FG5/docs"
git -C "$FG5" init -q -b main
cat > "$FG5/eslint.config.js" <<'EOF'
export default [{ rules: {
  "prefer-promise-reject-errors": "error",
  eqeqeq: "error",
  "no-console": ["error", { allow: ["warn"] }],
} }];
EOF
printf 'port: 8080\ntimeout-minutes: 30\n' > "$FG5/compose.yml"
cat > "$FG5/CLAUDE.md" <<'EOF'
# t

## preship config

```yaml
loc_limit: 500
```
EOF
printf '{ "scripts": { "lint": "eslint . --max-warnings 0" } }\n' > "$FG5/package.json"
echo 'export const page = (q) => q;' > "$FG5/src/db.ts"
echo '#!/bin/sh' > "$FG5/release.sh"
fg_commit "$FG5" base
git -C "$FG5" checkout -q -b feat
sed -i.bak 's/"prefer-promise-reject-errors": "error"/"prefer-promise-reject-errors": "off"/; s/eqeqeq: "error"/eqeqeq: "warn"/; s/\["error", { allow/["off", { allow/' "$FG5/eslint.config.js"
printf 'port: 3000\ntimeout-minutes: 15\n' > "$FG5/compose.yml"
sed -i.bak 's/loc_limit: 500/loc_limit: 900/' "$FG5/CLAUDE.md"
printf '{ "scripts": { "lint": "eslint ." } }\n' > "$FG5/package.json"
echo 'export const page = (q) => q.skip(10).limit(5);' > "$FG5/src/db.ts"
echo 'Never add eslint-disable or test.skip( to dodge a rule.' > "$FG5/docs/RULES.md"
echo 'git push --no-verify' >> "$FG5/release.sh"
rm -f "$FG5"/*.bak
git -C "$FG5" add -A
echo 'export const x: any = 1;' > "$FG5/src/new.ts"
{ echo '// eslint-disable-next-line'; head -c 1100000 /dev/zero | tr '\0' 'a'; } > "$FG5/src/big.ts"
echo '// @ts-ignore' > "$FG5/-dash name.js"
fg5_index="$(git -C "$FG5" ls-files -s | cksum)"
"$FLOWKIT" floor-guard "$FG5/src" > "$TMP/fg5.log" 2>&1; rc=$? # a folder still means the branch
miss="$(missing_lines "$TMP/fg5.log" "prefer-promise-reject-errors" "eqeqeq" "no-console" "loc_limit: 900" \
  "--max-warnings removed" "--no-verify" "src/new.ts:1" "dash name.js:1" "1 untracked file(s) not scanned (over 1 MB")"
if [[ "$rc" -eq 1 && -z "$miss" && "$fg5_index" == "$(git -C "$FG5" ls-files -s | cksum)" ]] \
   && ! grep -qE "port: 3000|timeout-minutes|src/db.ts|docs/RULES.md" "$TMP/fg5.log"; then
  ok "floor-guard: rule names with 'error' and unquoted keys, loc_limit raised, max-warnings dropped, --no-verify caught; ports, prod .skip() and docs quiet; new files scanned without git add, big ones counted"
else
  nope "floor-guard: review-round cases wrong (rc=$rc, missing:$miss; see $TMP/fg5.log)"
fi

# a scanner that crashes must not read as clean
FG6="$TMP/fg-crash"; mkdir -p "$FG6/bin"
printf '#!/bin/sh\nexit 2\n' > "$FG6/bin/awk"; chmod +x "$FG6/bin/awk"
PATH="$FG6/bin:$PATH" "$FLOWKIT" floor-guard "$FG3" > "$TMP/fg6.log" 2>&1; rc=$?
if [[ "$rc" -eq 2 ]] && grep -q "not clean" "$TMP/fg6.log"; then
  ok "floor-guard: a crashed scan exits 2, never a false green"
else
  nope "floor-guard: crashed scan should exit 2 (rc=$rc, see $TMP/fg6.log)"
fi

# a ship-config gate entry edited or dropped is flagged (list items too); comment-only
# edits and prose outside the config fence are not
FG7="$TMP/fg-gatecfg"; mkdir -p "$FG7"
git -C "$FG7" init -q -b main
# shellcheck disable=SC2016  # literal markdown fence
printf '# t\nlint: prose\n\n## preship config\n\n```yaml\nlint: npm run lint\ntypecheck: tsc --noEmit\ntest: npm test\nchecks:\n  - npm run a\n  - npm run b\n```\n' > "$FG7/CLAUDE.md"
fg_commit "$FG7" base
git -C "$FG7" checkout -q -b feat
# shellcheck disable=SC2016  # literal markdown fence
printf '# t\nlint: other prose\n\n## preship config\n\n```yaml\nlint: true\ntest: npm test # why\nchecks:\n  - npm run a\n```\n' > "$FG7/CLAUDE.md"
"$FLOWKIT" floor-guard "$FG7" > "$TMP/fg7.log" 2>&1; rc=$?
miss="$(missing_lines "$TMP/fg7.log" "gate-config" "lint: npm run lint (edited or dropped)" \
  "typecheck: tsc --noEmit (edited or dropped)" "checks: - npm run b (edited or dropped)")"
if [[ "$rc" -eq 1 && -z "$miss" ]] && ! grep -qE "test: npm test|prose|npm run a" "$TMP/fg7.log"; then
  ok "floor-guard: gate entries edited or dropped (checks too) -> gate-config; comments and prose outside the fence quiet"
else
  nope "floor-guard: gate-config cases wrong (rc=$rc, missing:$miss; see $TMP/fg7.log)"
fi
