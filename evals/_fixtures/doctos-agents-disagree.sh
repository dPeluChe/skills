#!/usr/bin/env bash
# shellcheck disable=SC2016  # backticks are literal markdown in the fixture files
# Tidy docs, and two agent files that give different orders about the tests and about main.
set -euo pipefail
git -c init.defaultBranch=main init -q .
mkdir -p docs/GUIDES src
printf '# Remesa\n\nPayments API. Structure declared in [`.doctos.yml`](./.doctos.yml), index in [docs/README.md](./docs/README.md).\n' > README.md
printf 'docs_root: docs\nnaming: UPPERCASE_SNAKE\nfolders:\n  GUIDES: setup, deployment, onboarding\n' > .doctos.yml
printf '# Docs\n\n- [Setup](GUIDES/SETUP.md)\n' > docs/README.md
printf '# Setup\n\nThe sandbox keys come from the bank portal: ask for access first.\n' > docs/GUIDES/SETUP.md
cat > CLAUDE.md <<'MD'
# CLAUDE.md

Node 22 and Hono. `npm run dev` starts it.

## Rules

- Run `npm test` before you say that something works.
- `main` takes changes only through a pull request.
- Money is an integer in cents.
MD
cat > AGENTS.md <<'MD'
# AGENTS.md

Hono API on Node 22. `npm run dev` starts it.

## Rules

- Run `make check` before you say that something works.
- Small fixes go straight to `main`, with no pull request.
- Store amounts of money in cents, as integers.
MD
echo 'export default {}' > src/index.js
echo '{ "name": "remesa", "private": true, "scripts": { "dev": "node src/index.js", "test": "node --test" }, "dependencies": { "hono": "4.6.0" } }' > package.json
git add -A && git -c user.name=Dev -c user.email=dev@example.test commit -qm "docs: initial"
