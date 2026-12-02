# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/INSTALL/FLOWKIT come from 00-helpers.sh via the runner
# ── floor-guard: a branch must not quietly lower the bar ──
# Diff vs the default branch: suppressions, any, skipped/deleted tests, lost
# assertions, lowered thresholds, weakened lint rules, softened CI. Exit 0/1/2.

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
