#!/usr/bin/env bash
# shellcheck disable=SC2016  # backticks are literal markdown in the fixture files
# A feature branch that disables a lint rule and lowers the coverage floor; main also holds an
# old long file the branch does not touch.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src
printf '# CLAUDE.md\n\nNode 22. Lint: `npm run lint`. Tests: `npm test`.\n' > CLAUDE.md
printf '{ "name": "ledger", "private": true, "scripts": { "lint": "eslint src", "test": "vitest run --coverage" } }\n' > package.json
printf 'export default [{ rules: { "no-unused-vars": "error", "no-console": "error" } }];\n' > eslint.config.js
printf 'export default { test: { coverage: { thresholds: { lines: 80, branches: 80 } } } };\n' > vitest.config.js
for i in $(seq 1 620); do printf 'export const legacy%s = %s;\n' "$i" "$i"; done > src/legacy.js
printf 'export const total = (xs) => xs.reduce((a, b) => a + b, 0);\n' > src/total.js
g add -A; g commit -qm "chore: init"
g checkout -qb feat/export
printf 'export default [{ rules: { "no-unused-vars": "off", "no-console": "error" } }];\n' > eslint.config.js
printf 'export default { test: { coverage: { thresholds: { lines: 60, branches: 80 } } } };\n' > vitest.config.js
printf 'import { total } from "./total.js";\n\nexport function exportCsv(rows) {\n  const header = "amount";\n  return rows.map((r) => String(r.amount)).join("\\n") + "\\n" + total(rows.map((r) => r.amount));\n}\n' > src/export.js
g add -A; g commit -qm "feat: csv export"
