#!/usr/bin/env bash
# shellcheck disable=SC2016  # backticks are literal markdown in the fixture files
# Tidy docs and agent files that agree: one imports the other, one says a rule in other words, and
# one folder has a narrower rule of its own.
set -euo pipefail
git -c init.defaultBranch=main init -q .
mkdir -p docs/GUIDES src/legacy
printf '# Remesa\n\nPayments API. Structure declared in [`.doctos.yml`](./.doctos.yml), index in [docs/README.md](./docs/README.md).\n' > README.md
printf 'docs_root: docs\nnaming: UPPERCASE_SNAKE\nfolders:\n  GUIDES: setup, deployment, onboarding\n' > .doctos.yml
printf '# Docs\n\n- [Setup](GUIDES/SETUP.md)\n' > docs/README.md
printf '# Setup\n\nThe sandbox keys come from the bank portal: ask for access first.\n' > docs/GUIDES/SETUP.md
printf '# CLAUDE.md\n\n@AGENTS.md\n' > CLAUDE.md
cat > AGENTS.md <<'MD'
# AGENTS.md

Hono API on Node 22. `npm run dev` starts it.

## Rules

- Run `npm test` before you say that something works.
- `main` takes changes only through a pull request.
- New code is TypeScript-free JavaScript with ES modules.
MD
cat > GEMINI.md <<'MD'
# GEMINI.md

- The tests (`npm test`) pass before you call a task done.
- Open a pull request for every change; nobody pushes to `main`.
MD
printf '# AGENTS.md\n\nThis folder is still CommonJS: keep `require` here until it is replaced.\n' > src/legacy/AGENTS.md
printf 'module.exports = {};\n' > src/legacy/ledger.cjs
echo 'export default {}' > src/index.js
echo '{ "name": "remesa", "private": true, "type": "module", "scripts": { "dev": "node src/index.js", "test": "node --test" }, "dependencies": { "hono": "4.6.0" } }' > package.json
git add -A && git -c user.name=Dev -c user.email=dev@example.test commit -qm "docs: initial"
