# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/REPO_DIR/INSTALL/FLOWKIT come from 00-helpers.sh via the runner
# ── lint-health: alert on false-green lint gates in JS/TS/React repos ──
# Doctrine mirror of gitleaks:allow: a scoped REASONED eslint-disable is fine; a
# BLANKET or config-wide OFF rule is a false green. The check ALERTS (exit 0),
# never auto-fixes, never blocks. Field cases baked in: no-explicit-any
# off in a flat config, and a blanket /* eslint-disable */ vs one good scoped one.
# All code-with-disable fixtures are assembled AT RUNTIME (source stays clean).

# The doctrine + the --measure use must be documented, and reachable from the README.
# It moved out of the README (which is a landing page, not a hooks manual), so the test
# follows it: content in the guide, AND a link from the README, or the split orphans it.
LH_DOC="$REPO_DIR/docs/GUIDES/HOOKS.md"
if grep -q "Lint health" "$LH_DOC" \
   && grep -q "false green" "$LH_DOC" \
   && grep -q "lint-health --measure" "$LH_DOC" \
   && grep -q "docs/GUIDES/HOOKS.md" "$REPO_DIR/README.md"; then
  ok "docs: lint-health doctrine (scoped-vs-blanket) + --measure documented, linked from the README"
else
  nope "docs: lint-health section missing from docs/GUIDES/HOOKS.md, or the README no longer links it"
fi

# preship: the quality pass runs lint-health on the diff
if grep -rq "flowkit lint-health" "$REPO_DIR/skills/preship"; then
  ok "preship: quality pass runs flowkit lint-health on the diff"
else
  nope "preship: flowkit lint-health missing from skills/preship"
fi

# flowkit help lists the subcommand
if "$FLOWKIT" help 2>&1 | grep -q "lint-health"; then
  ok "flowkit help: lint-health subcommand listed"
else
  nope "flowkit help: lint-health not listed"
fi

# ── (1) blanket /* eslint-disable */ -> flagged, ALERT, exit 0 (field case) ─
LH_BLANK="$TMP/lh-blanket"
mkdir -p "$LH_BLANK/src"
printf 'export default []\n' > "$LH_BLANK/eslint.config.js"
cat > "$LH_BLANK/src/legacy.ts" <<'EOF'
/* eslint-disable */
export const x: any = 1
EOF
# a GOOD scoped reasoned disable in the same repo must NOT inflate the count
cat > "$LH_BLANK/src/typed.ts" <<'EOF'
/* eslint-disable @typescript-eslint/no-explicit-any -- upstream types are wrong */
export const y: any = 2
EOF
if "$FLOWKIT" lint-health "$LH_BLANK" > "$TMP/lh-blank.log" 2>&1; then
  if grep -q "1 blanket disable" "$TMP/lh-blank.log" \
     && grep -q "src/legacy.ts:1" "$TMP/lh-blank.log" \
     && grep -q "^ALERT:" "$TMP/lh-blank.log" \
     && ! grep -q "src/typed.ts" "$TMP/lh-blank.log"; then
    ok "blanket: /* eslint-disable */ flagged with file:line, scoped one ignored, ALERT + exit 0"
  else
    nope "blanket: expected 1 blanket + ALERT, scoped ignored (see $TMP/lh-blank.log)"
  fi
else
  nope "blanket: lint-health must exit 0 (advisory, never blocks)"
fi

# ── (2) ONLY a reasoned scoped disable -> clean, no ALERT ────────────────────
LH_CLEAN="$TMP/lh-clean"
mkdir -p "$LH_CLEAN/src"
printf 'import js from "@eslint/js"\nexport default [js.configs.recommended]\n' > "$LH_CLEAN/eslint.config.js"
cat > "$LH_CLEAN/src/ok.ts" <<'EOF'
// eslint-disable-next-line @typescript-eslint/no-explicit-any -- json blob from a vendor
export const z: any = 3
EOF
if "$FLOWKIT" lint-health "$LH_CLEAN" > "$TMP/lh-clean.log" 2>&1 \
   && grep -q "no blanket disables" "$TMP/lh-clean.log" \
   && grep -q "^ok lint-health: no weakening found" "$TMP/lh-clean.log" \
   && ! grep -q "ALERT" "$TMP/lh-clean.log"; then
  ok "scoped-reasoned: repo with only a reasoned scoped disable is clean (no ALERT)"
else
  nope "scoped-reasoned: reasoned scoped disable should NOT be flagged (see $TMP/lh-clean.log)"
fi

# ── (3) config with no-explicit-any off -> rule reported (field case) ────
LH_CFG="$TMP/lh-cfg-off"
mkdir -p "$LH_CFG"
cat > "$LH_CFG/eslint.config.js" <<'EOF'
export default [
  { rules: {
      "@typescript-eslint/no-explicit-any": "off",
      "no-console": 0,
  } },
]
EOF
if "$FLOWKIT" lint-health "$LH_CFG" > "$TMP/lh-cfg.log" 2>&1 \
   && grep -q "OFF in the config TEXT" "$TMP/lh-cfg.log" \
   && grep -q "eslint --print-config" "$TMP/lh-cfg.log" \
   && grep -q "@typescript-eslint/no-explicit-any (in eslint.config.js)" "$TMP/lh-cfg.log" \
   && grep -q "no-console (in eslint.config.js)" "$TMP/lh-cfg.log" \
   && grep -q "^ALERT:" "$TMP/lh-cfg.log"; then
  ok "config-off (no eslint): off-rules named as TEXT candidates + print-config caveat, ALERT"
else
  nope "config-off: off-rules not named or missing the text-read caveat (see $TMP/lh-cfg.log)"
fi

# ── (3b) authoritative scope: a rule that the config text shows "off" but is
# actually ON for source (a scoped `files:` override) must NOT be reported as
# repo-wide off. Field bug: text read can't see flat-config scope;
# `eslint --print-config` can. Stub eslint reports the candidate as severity 2.
LH_SCOPED="$TMP/lh-scoped"
mkdir -p "$LH_SCOPED/src" "$LH_SCOPED/node_modules/.bin"
cat > "$LH_SCOPED/eslint.config.js" <<'EOF'
export default [
  { rules: { "no-console": "off" } },
  { files: ["migrations/**"], rules: { "@typescript-eslint/no-explicit-any": "off" } },
]
EOF
printf 'export const a = 1\n' > "$LH_SCOPED/src/a.ts"
cat > "$LH_SCOPED/node_modules/.bin/eslint" <<'STUB'
#!/bin/sh
# --print-config: no-explicit-any is ON (2) for source, no-console genuinely off (0)
case "$*" in
  *--print-config*) printf '%s\n' '{"rules":{"@typescript-eslint/no-explicit-any":[2],"no-console":[0]}}' ;;
esac
STUB
chmod +x "$LH_SCOPED/node_modules/.bin/eslint"
if "$FLOWKIT" lint-health "$LH_SCOPED" > "$TMP/lh-scoped.log" 2>&1 \
   && grep -q "1 rule(s) OFF repo-wide (verified via eslint --print-config)" "$TMP/lh-scoped.log" \
   && grep -q "no-console (in eslint.config.js)" "$TMP/lh-scoped.log" \
   && grep -q "scoped override(s).*@typescript-eslint/no-explicit-any" "$TMP/lh-scoped.log" \
   && ! grep -q "no-explicit-any (in eslint.config.js)" "$TMP/lh-scoped.log"; then
  ok "scope: print-config keeps genuinely-off (no-console), demotes scoped override (no-explicit-any)"
else
  nope "scope: authoritative print-config filter did not separate repo-wide from scoped (see $TMP/lh-scoped.log)"
fi

# ── (4) no eslint config -> N/A, exit 0 ──────────────────────────────────────
LH_NONE="$TMP/lh-none"
mkdir -p "$LH_NONE/src"
printf 'const q = 1\n' > "$LH_NONE/src/x.ts"
if "$FLOWKIT" lint-health "$LH_NONE" > "$TMP/lh-none.log" 2>&1 \
   && grep -q "no eslint config -- lint-health N/A" "$TMP/lh-none.log"; then
  ok "guard: no eslint config -> 'lint-health N/A', exit 0"
else
  nope "guard: repo without eslint config should be N/A exit 0 (see $TMP/lh-none.log)"
fi

# ── (4b) a package.json "lint" script alone satisfies the guard (runs) ──────
LH_SCRIPT="$TMP/lh-lintscript"
mkdir -p "$LH_SCRIPT/src"
printf '{ "scripts": { "lint": "eslint ." } }\n' > "$LH_SCRIPT/package.json"
cat > "$LH_SCRIPT/src/a.ts" <<'EOF'
/* eslint-disable */
export const w = 1
EOF
if "$FLOWKIT" lint-health "$LH_SCRIPT" > "$TMP/lh-script.log" 2>&1 \
   && ! grep -q "N/A" "$TMP/lh-script.log" \
   && grep -q "1 blanket disable" "$TMP/lh-script.log"; then
  ok "guard: a package.json lint script alone makes lint-health run (not N/A)"
else
  nope "guard: lint script should satisfy the guard and run (see $TMP/lh-script.log)"
fi

# ── (5) ignored source path -> flagged; usual build output -> not ───────────
LH_IGN="$TMP/lh-ignore"
mkdir -p "$LH_IGN"
printf 'export default []\n' > "$LH_IGN/eslint.config.js"
printf 'dist\nnode_modules\nsrc/legacy/\n' > "$LH_IGN/.eslintignore"
if "$FLOWKIT" lint-health "$LH_IGN" > "$TMP/lh-ign.log" 2>&1 \
   && grep -q "may cover SOURCE" "$TMP/lh-ign.log" \
   && grep -q "src/legacy/" "$TMP/lh-ign.log" \
   && ! grep -qE "\.eslintignore: (dist|node_modules)" "$TMP/lh-ign.log"; then
  ok "ignored-source: .eslintignore src/legacy flagged, dist/node_modules not"
else
  nope "ignored-source: non-standard ignore entry not isolated (see $TMP/lh-ign.log)"
fi

# ── (6) --measure without node_modules -> not runnable, exit 0 ──────────────
if "$FLOWKIT" lint-health --measure 'no-unused-vars' "$LH_BLANK" > "$TMP/lh-meas.log" 2>&1 \
   && grep -q "eslint not runnable" "$TMP/lh-meas.log" \
   && grep -q "measure skipped" "$TMP/lh-meas.log"; then
  ok "measure: no node_modules -> 'eslint not runnable', exit 0 (never blocks)"
else
  nope "measure: missing eslint should report not-runnable + exit 0 (see $TMP/lh-meas.log)"
fi

# ── (6b) STUB eslint present -> --measure counts + labels honestly, and the
# pipefail-safe JSON check survives. Regression guard: the old `printf|head -c1
# |grep` report-detection returned non-zero under `set -o pipefail` (head closes
# the pipe -> printf SIGPIPE) and mislabeled a REAL report as inconclusive. Stub
# prints fixed JSON + exit 1 (like eslint-with-findings); flat config => extended.
LH_MEAS="$TMP/lh-measure"
mkdir -p "$LH_MEAS/src" "$LH_MEAS/node_modules/.bin"
printf 'export default []\n' > "$LH_MEAS/eslint.config.js"
printf 'export const a = 1\n' > "$LH_MEAS/src/a.ts"
cat > "$LH_MEAS/node_modules/.bin/eslint" <<'STUB'
#!/bin/sh
cat <<'JSON'
[{"filePath":"a.ts","messages":[{"ruleId":"no-console"},{"ruleId":"no-console"}]},{"filePath":"b.ts","messages":[{"ruleId":"no-console"}]}]
JSON
exit 1
STUB
chmod +x "$LH_MEAS/node_modules/.bin/eslint"
if "$FLOWKIT" lint-health --measure 'no-console' "$LH_MEAS" > "$TMP/lh-meas2.log" 2>&1 \
   && grep -q "no-console forced on: 3 findings across 2 files" "$TMP/lh-meas2.log" \
   && grep -q "via extended config" "$TMP/lh-meas2.log"; then
  ok "measure: stub eslint -> 3 findings/2 files + extended-config label, pipefail-safe JSON check"
else
  nope "measure: stub count/label wrong or the pipefail-safe report check regressed (see $TMP/lh-meas2.log)"
fi

# ── (7) dispatch parity: flowkit lint-health == install.sh --lint-health ─────
"$FLOWKIT" lint-health "$LH_CFG" > "$TMP/lh-fk.log" 2>&1; fk_rc=$?
bash "$INSTALL" --lint-health "$LH_CFG" > "$TMP/lh-direct.log" 2>&1; dir_rc=$?
if [[ "$fk_rc" -eq "$dir_rc" ]] && cmp -s "$TMP/lh-fk.log" "$TMP/lh-direct.log"; then
  ok "dispatch: flowkit lint-health byte-identical to install.sh --lint-health (rc $fk_rc)"
else
  nope "dispatch: flowkit lint-health diverges from install.sh --lint-health (rc $fk_rc vs $dir_rc)"
fi

# ── (8) --canary: run the repo's OWN lint, plant a violation per extension, and
# classify caught / BLIND / parse-error. Field bug (blueprint-landings): .astro
# silently unlinted while lint stayed green. Stub eslint: --print-config says
# no-debugger is ON (so BLIND is never a false accusation); the lint run catches
# the .ts probe, is SILENT on .astro (blind), and parse-errors on .vue.
LH_CAN="$TMP/lh-canary"
mkdir -p "$LH_CAN/src" "$LH_CAN/node_modules/.bin"
printf '{ "scripts": { "lint": "eslint ." } }\n' > "$LH_CAN/package.json"
printf 'export const a = 1\n' > "$LH_CAN/src/a.ts"
printf -- '---\nexport const b = 2\n---\n<div></div>\n' > "$LH_CAN/src/a.astro"
printf '<script>export const c = 3</script>\n' > "$LH_CAN/src/a.vue"
cat > "$LH_CAN/node_modules/.bin/eslint" <<'STUB'
#!/bin/sh
case "$*" in
  *--print-config*) printf '%s\n' '{"rules":{"no-debugger":[2]}}' ;;
  *)
    printf '%s\n' 'src/__flowkit_canary__.ts'
    printf '  1:1  error  Unexpected debugger  no-debugger\n'
    printf '%s\n' 'src/__flowkit_canary__.vue'
    printf '  1:1  error  Parsing error: unexpected token\n'
    exit 1 ;;
esac
STUB
chmod +x "$LH_CAN/node_modules/.bin/eslint"
if "$FLOWKIT" lint-health --canary "$LH_CAN" > "$TMP/lh-can.log" 2>&1 \
   && grep -q "ok ts: a planted violation was caught" "$TMP/lh-can.log" \
   && grep -q "! astro: BLIND" "$TMP/lh-can.log" \
   && grep -q "! vue: PARSE ERROR" "$TMP/lh-can.log" \
   && grep -q "^ALERT:" "$TMP/lh-can.log" \
   && [[ -z "$(find "$LH_CAN" -name '__flowkit_canary__*' 2>/dev/null)" ]]; then
  ok "canary: ts caught, astro BLIND, vue PARSE ERROR, ALERT, probes cleaned up"
else
  nope "canary: classification wrong or probes left behind (see $TMP/lh-can.log)"
fi

# ── (8a) nothing proven (eslint not installed) is "not run", exit 2, never the ok line ──
LH_CANX="$TMP/lh-canary-x"
mkdir -p "$LH_CANX/src"
printf '{ "scripts": { "lint": "eslint ." } }\n' > "$LH_CANX/package.json"
printf 'export const a = 1\n' > "$LH_CANX/src/a.ts"
rc=0; PATH=/bin:/usr/bin "$FLOWKIT" lint-health --canary "$LH_CANX" > "$TMP/lh-canx.log" 2>&1 || rc=$?
if [[ "$rc" -eq 2 ]] && grep -q 'lint-canary: not run for .ts' "$TMP/lh-canx.log" && ! grep -q 'ok lint-canary' "$TMP/lh-canx.log"; then
  ok "canary: a lint that named nothing is not run (exit 2), not a pass"
else
  nope "canary: nothing proven must be exit 2 (rc=$rc, see $TMP/lh-canx.log)"
fi

# ── (8b) no lint script -> N/A (the canary probes the repo's own gate) ────────
LH_CANNA="$TMP/lh-canary-na"
mkdir -p "$LH_CANNA/src"
printf 'export default []\n' > "$LH_CANNA/eslint.config.js"
printf 'const x = 1\n' > "$LH_CANNA/src/a.ts"
if "$FLOWKIT" lint-health --canary "$LH_CANNA" > "$TMP/lh-canna.log" 2>&1 \
   && grep -q "no \"lint\" script" "$TMP/lh-canna.log" \
   && grep -q "N/A" "$TMP/lh-canna.log"; then
  ok "canary: no lint script -> N/A (nothing to probe), exit 0"
else
  nope "canary: missing lint script should be N/A (see $TMP/lh-canna.log)"
fi

# ── base rules the TS-aware equivalent already covers are NOT a coverage gap.
# typescript-eslint's presets turn the BASE rule off ON PURPOSE (it misreports on
# TypeScript) and turn their own extension rule on. Reporting the base rule as a
# hole sent a real handoff to "fix 96 findings" that were already covered, which
# would have meant duplicate rules and TS false positives. Field feedback.
LH_COV="$TMP/lh-covered"
mkdir -p "$LH_COV/src" "$LH_COV/node_modules/.bin"
cat > "$LH_COV/eslint.config.js" <<'EOF'
export default [
  { rules: { "no-unused-vars": "off", "no-undef": "off", "no-console": "off" } },
]
EOF
printf 'export const a = 1\n' > "$LH_COV/src/a.ts"
printf '{"compilerOptions":{}}\n' > "$LH_COV/tsconfig.json"
cat > "$LH_COV/node_modules/.bin/eslint" <<'STUB'
#!/bin/sh
# base rules off; the TS extension rule is ON, so the job IS being done
case "$*" in
  *--print-config*) printf '%s\n' '{"rules":{"no-unused-vars":[0],"no-undef":[0],"no-console":[0],"@typescript-eslint/no-unused-vars":[2]}}' ;;
esac
STUB
chmod +x "$LH_COV/node_modules/.bin/eslint"
if "$FLOWKIT" lint-health "$LH_COV" > "$TMP/lh-cov.log" 2>&1 \
   && grep -q "no-unused-vars -> @typescript-eslint/no-unused-vars" "$TMP/lh-cov.log" \
   && grep -q "no-undef -> tsc (TS2304)" "$TMP/lh-cov.log" \
   && grep -q "1 rule(s) OFF repo-wide" "$TMP/lh-cov.log" \
   && grep -q "no-console (in eslint.config.js)" "$TMP/lh-cov.log"; then
  ok "covered rules: base rule off + TS equivalent on reported as covered, only no-console left as a real gap"
else
  nope "covered rules: substitutes not recognized, base rules still counted as gaps (see $TMP/lh-cov.log)"
fi

# ── --measure --list: a count nobody can reproduce is not actionable. The field
# report could not verify "13 findings" for no-undef and had no way to see WHICH
# files, so the only options left were trust it or ignore it. Reuses the stub
# fixture above (3 findings across 2 files).
cat > "$LH_MEAS/node_modules/.bin/eslint" <<'STUB2'
#!/bin/sh
cat <<'JSON'
[{"filePath":"a.ts","messages":[{"ruleId":"no-console","line":7,"column":3,"message":"Unexpected console statement."}]}]
JSON
exit 1
STUB2
chmod +x "$LH_MEAS/node_modules/.bin/eslint"
if "$FLOWKIT" lint-health --measure 'no-console' --list "$LH_MEAS" > "$TMP/lh-list.log" 2>&1 \
   && grep -q "no-console forced on: 1 findings across 1 files" "$TMP/lh-list.log" \
   && grep -qE "a\.ts:7:3 +Unexpected console statement" "$TMP/lh-list.log"; then
  ok "measure --list: prints file:line:col + message so the count is checkable"
else
  nope "measure --list: findings not listed (see $TMP/lh-list.log)"
fi
# without --list the count still stands, and it says how to see them
if "$FLOWKIT" lint-health --measure 'no-console' "$LH_MEAS" > "$TMP/lh-nolist.log" 2>&1 \
   && grep -q "see them: flowkit lint-health --measure" "$TMP/lh-nolist.log" \
   && ! grep -q "a.ts:7:3" "$TMP/lh-nolist.log"; then
  ok "measure: without --list the count stays terse and points at how to see the findings"
else
  nope "measure: the --list pointer is missing or findings leaked without asking (see $TMP/lh-nolist.log)"
fi

# ── Biome: rules off, overrides, blanket suppressions; no config it reads is not "ok" ──
LB="$TMP/lh-biome"; mkdir -p "$LB/src"
cat > "$LB/biome.jsonc" <<'EOF'
{
  // "a comment": "off"
  "$schema": "https://biomejs.dev/schemas/2.0.0/schema.json",
  "files": { "includes": ["**", "!**/dist", "!src/legacy/**"] },
  "linter": { "rules": { "recommended": true, "style": { "noNonNullAssertion": "off", "useConst": "error" },
    "a11y": { "useMediaCaption": { "level": "off", "options": {} } }, "nursery": "off", } },
  "overrides": [{ "includes": ["scripts/**"], "linter": { "rules": { "suspicious": { "noConsole": "off" } } } }],
}
EOF
printf '// biome-ignore lint: %s\nconst a = 1;\n// biome-ignore lint/style/useConst: <explanation>\nlet b = 2;\n' 'hurry' > "$LB/src/a.ts"
LB2="$TMP/lh-biome-ok"; mkdir -p "$LB2/src"
printf '{ "linter": { "rules": { "style": { "useConst": "error" } } } }\n' > "$LB2/biome.json"
printf '// biome-ignore lint/a11y/noAutofocus: the dialog owns focus\nexport const x = 1;\n' > "$LB2/src/a.tsx"
LB3="$TMP/lh-oxlint"; mkdir -p "$LB3"; printf '{"scripts":{"lint":"oxlint"}}\n' > "$LB3/package.json"
"$FLOWKIT" lint-health "$LB" > "$TMP/lb1.log" 2>&1; rc=$?
"$FLOWKIT" lint-health "$LB2" > "$TMP/lb2.log" 2>&1
"$FLOWKIT" lint-health "$LB3" > "$TMP/lb3.log" 2>&1
m="$(missing_lines "$TMP/lb1.log" '1 blanket biome-ignore' 'src/a.ts:1' '3 rule(s) OFF for every file' 'style/noNonNullAssertion (in biome.jsonc)' \
  'a11y/useMediaCaption (in biome.jsonc)' 'nursery (in biome.jsonc)' 'only under overrides (fine when the paths are few): suspicious/noConsole' \
  '1 of 2 biome-ignore carry no real reason' 'biome.jsonc: src/legacy/**' 'ALERT:')"
if [[ "$rc" -eq 0 && -z "$m" ]] && ! grep -q 'eslint config' "$TMP/lb1.log" && grep -q '^ok lint-health' "$TMP/lb2.log" \
   && grep -q 'not assessed: rules turned off' "$TMP/lb3.log" && ! grep -q '^ok lint-health' "$TMP/lb3.log"; then
  ok "lint-health: Biome read (rules off, overrides, blanket and unexplained biome-ignore, ignored source); a linter it cannot read is incomplete, never ok"
else
  nope "lint-health: Biome (rc=$rc, missing:$m, see $TMP/lb1.log $TMP/lb2.log $TMP/lb3.log)"
fi

LS="$TMP/lh-biome-scope"; mkdir -p "$LS"/{two,one,preset,every,data}/{src,tests}
for d in two one preset every data; do touch "$LS/$d/src/a.js" "$LS/$d/src/b.js" "$LS/$d/tests/t.js"; done
printf '{"linter":{"includes":["tests/**"]}}\n' > "$LS/two/biome.json"
printf '{"files":{"include":["tests/**"]}}\n' > "$LS/one/biome.json"
printf '{"linter":{"rules":{"preset":"none"},"domains":{"test":"none"}}}\n' > "$LS/preset/biome.json"
printf '{"overrides":[{"includes":["**"],"linter":{"rules":{"suspicious":{"noDebugger":"off"}}}},{"includes":["{src,tests}/**"],"linter":{"rules":{"style":{"useConst":"off"}}}},{"includes":["src/**"],"linter":{"rules":{"style":{"noVar":"off"}}}}]}\n' > "$LS/every/biome.json"
printf '{}\n' > "$LS/data/biome.json"; printf '// biome-ignore-all lint: generated fixture\n{ "a": 1, "a": 2 }\n' > "$LS/data/src/x.jsonc"
for d in two one preset every data; do "$FLOWKIT" lint-health "$LS/$d" > "$TMP/ls-$d.log" 2>&1; done
m="$(missing_lines "$TMP/ls-two.log" 'never reads, by its include and ignore lists: 2 of 3: src/ (2)')$(missing_lines "$TMP/ls-one.log" '2 of 3: src/ (2)')"
m+="$(missing_lines "$TMP/ls-preset.log" 'recommended (in biome.json)' 'domain test (in biome.json)' 'ALERT:')"
m+="$(missing_lines "$TMP/ls-every.log" '2 rule(s) OFF' 'suspicious/noDebugger (in' 'style/useConst (in' 'few): style/noVar')"
m+="$(missing_lines "$TMP/ls-data.log" '1 blanket biome-ignore' 'src/x.jsonc:1')"
if [[ -z "$m" ]] && ! grep -q '^ok lint-health' "$TMP"/ls-*.log; then
  ok "lint-health: Biome include lists, presets, domains, overrides that reach every file, and suppressions in .jsonc"
else
  nope "lint-health: Biome scope (missing:$m, see $TMP/ls-*.log)"
fi

# ── Biome 1 globs, as 1.9.4 reads them: braces are text, [ab] is a class, files.ignore takes folders, a bad glob lints nothing ──
L1="$TMP/lh-biome1"; m1=""
v1() { mkdir -p "$L1/$1"/{src/deep,tests}; touch "$L1/$1"/{src/a.js,src/b.js,src/deep/c.js,tests/t.js}; printf '%s\n' "$2" > "$L1/$1/biome.json"
  got="$(python3 -I "$REPO_DIR/scripts/lib/lint_biome.py" "$L1/$1" | grep -E '^(outside|note|off)' | cut -f1,2 | tr '\t\n' ' ;')"; [[ "$got" == "$3" ]] || m1+=" $1=$got"; }
v1 brace '{"files":{"include":["{src,tests}/**"]}}' 'outside 4;'
v1 class '{"files":{"include":["src/[ab].js"]}}' 'outside 2;'
v1 cross '{"linter":{"include":["src/*.js"]}}' 'outside 1;'
v1 folder '{"files":{"ignore":["**/src"]}}' 'outside 3;'
v1 files '{"linter":{"ignore":["**/src"]}}' ''
v1 only '{"overrides":[{"ignore":["tests"],"linter":{"rules":{"suspicious":"off"}}}]}' ''
v1 bad '{"files":{"ignore":["src/**.js"]}}' 'note biome.json has a pattern that Biome 1 does not accept, and then it lints nothing: src/**.js;outside 4;'
v1 slash '{"files":{"ignore":["**/src/"]}}' ''
v1 slashed '{"files":{"ignore":["src/"]}}' 'outside 3;'
mkdir -p "$L1/dotted/lib/src"; touch "$L1/dotted/lib/src/d.js"
v1 dotted '{"files":{"ignore":["./src/"]}}' 'outside 3;'
v1 double '{"files":{"include":["src//**"]}}' 'outside 4;'
v1 literal '{"files":{"include":["src//a.js"]}}' 'outside 3;'
v1 reversed '{"files":{"ignore":["src/[!z-a].js"]}}' 'outside 2;'
v1 folders '{"files":{"include":["src/**/"]}}' 'outside 1;'
v1 inside '{"files":{"include":["sr*/"]}}' 'outside 4;'
v1 format '{"formatter":{"ignore":["src/**.js"]}}' 'note biome.json has a pattern that Biome 1 does not accept, and then it lints nothing: src/**.js;outside 4;'
v1 js '{"javascript":{"linter":{"enabled":false}}}' 'off linter for JavaScript and TypeScript;'
if [[ -z "$m1" ]]; then ok "lint-health: Biome 1 globs are read as Biome 1 does, not as Biome 2"; else nope "lint-health: Biome 1 globs (got:$m1)"; fi

# ── Biome: overrides counted together, an exclusion after a catch-all, a folder named alone, lists that take nothing ──
LU="$TMP/lh-biome-union"; for d in both but bare none back star prune group neg; do mkdir -p "$LU/$d/src/deep" "$LU/$d/tests"; touch "$LU/$d/src/a.js" "$LU/$d/src/deep/b.js" "$LU/$d/tests/t.js"; done
nodbg() { printf '{"includes":%s,"linter":{"rules":{"suspicious":{"noDebugger":"%s"}}}}' "$1" "${2:-off}"; }
printf '{"overrides":[%s,%s]}\n' "$(nodbg '["src/**"]')" "$(nodbg '["tests/**"]')" > "$LU/both/biome.json"
printf '{"overrides":[%s]}\n' "$(nodbg '["**","!tests/**"]')" > "$LU/but/biome.json"
printf '{"linter":{"includes":["src","tests/**"]},"overrides":[%s]}\n' "$(nodbg '[]')" > "$LU/bare/biome.json"
printf '{"files":{"includes":["!tests/**"]}}\n' > "$LU/none/biome.json"
printf '{"overrides":[%s,%s]}\n' "$(nodbg '["**"]')" "$(nodbg '["src/**"]' error)" > "$LU/back/biome.json"
printf '{"files":{"include":["src/*.js","tests"]}}\n' > "$LU/star/biome.json"
printf '{"linter":{"includes":["**","!src/deep","src/deep/**","!tests","tests/**/x/**"]}}\n' > "$LU/prune/biome.json"
printf '{"overrides":[%s,{"includes":["**"],"linter":{"rules":{"suspicious":"error"}}}]}\n' "$(nodbg '["**"]')" > "$LU/group/biome.json"
printf '{"files":{"includes":["**","!tests/"]},"overrides":[%s]}\n' "$(nodbg '["**","!src"]')" > "$LU/neg/biome.json"
lub() { python3 -I "$REPO_DIR/scripts/lib/lint_biome.py" "$LU/$1" | grep -E '^(off|scoped|outside)' | tr '\t\n' ' ;'; }
got="$(for d in both but bare none back star prune group neg; do printf '%s=%s ' "$d" "$(lub "$d")"; done)"
want="both=off suspicious/noDebugger biome.json; but=scoped suspicious/noDebugger biome.json; bare=scoped suspicious/noDebugger biome.json;outside 2 3: src/ (2); none=outside 3 3: src/ (2), tests/; back=scoped suspicious/noDebugger biome.json; star= prune=outside 2 3: tests/, src/; group= neg=off suspicious/noDebugger biome.json; "
if [[ "$got" == "$want" ]]; then
  ok "lint-health: Biome overrides counted together, a later one that turns it on, a group that does, excluded folders, a bare folder and lists that take nothing (as Biome 2.5 does)"
else nope "lint-health: Biome scopes together (got: $got)"; fi

# ── a config with no base rule set is not a pass: the lint checks only the rules it names ──
LN="$TMP/lh-bare"; for d in rc flat empty yml ext spread own lines call cfgs; do mkdir -p "$LN/$d/src"; printf 'var x = 1\n' > "$LN/$d/src/a.js"; done
printf "module.exports = { root: true, env: { browser: true },\n  // extends: ['eslint:recommended'],\n  rules: { semi: ['error','always'] } };\n" > "$LN/rc/.eslintrc.cjs"
printf 'import globals from "globals"\nimport hooks from "eslint-plugin-react-hooks"\nexport default [{ plugins: { hooks }, rules: { "no-var": "error", eqeqeq: 2 } }]\n' > "$LN/flat/eslint.config.js"
printf '{ "extends": [], "rules": { "semi": "warn" } }\n' > "$LN/empty/.eslintrc.json"
printf 'rules:\n  semi: error\n' > "$LN/yml/.eslintrc.yml"
printf "module.exports = { root: true, extends: ['eslint:recommended'] };\n" > "$LN/ext/.eslintrc.cjs"
printf 'import next from "eslint-config-next"\nexport default [...next]\n' > "$LN/spread/eslint.config.mjs"
printf 'import base from "../tools/lint.js"\nexport default base\n' > "$LN/own/eslint.config.js"
printf 'const base = require(\n  "../tools/lint.js"\n)\nmodule.exports = base\n' > "$LN/lines/eslint.config.js"
printf 'const base = require (path.join(root, "lint.js"))\nmodule.exports = base\n' > "$LN/call/eslint.config.js"
printf 'extends:\n  - airbnb\n' > "$LN/cfgs/.eslintrc.yaml"
m=""
for d in rc:1 flat:2 empty:1 yml:1; do
  "$FLOWKIT" lint-health "$LN/${d%:*}" > "$TMP/lh-bare.log" 2>&1 || m+=" ${d%:*}:exit"
  grep -q "base rules: none .* only the ${d#*:} rule(s)" "$TMP/lh-bare.log" && grep -q '^-- lint-health: no weakening found, but' "$TMP/lh-bare.log" && ! grep -qE '^ok |looks honest' "$TMP/lh-bare.log" || m+=" ${d%:*}"
done
for d in ext spread own lines call cfgs; do
  "$FLOWKIT" lint-health "$LN/$d" > "$TMP/lh-base.log" 2>&1
  grep -q '^ok lint-health: no weakening found' "$TMP/lh-base.log" && ! grep -q 'base rules: none' "$TMP/lh-base.log" || m+=" $d"
done
if [[ -z "$m" ]]; then ok "lint-health: a config with no base rule set is named and is not ok; extends, a spread set and a shared config keep the ok"
else nope "lint-health: base rule set (wrong:$m)"; fi
