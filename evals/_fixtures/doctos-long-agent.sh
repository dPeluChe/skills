#!/usr/bin/env bash
# shellcheck disable=SC2016  # backticks are literal markdown in the fixture files
# Tidy docs, and a CLAUDE.md of 240 lines: rules an agent needs plus two long walkthroughs.
set -euo pipefail
git -c init.defaultBranch=main init -q .
mkdir -p docs/GUIDES src
printf '# Inventa\n\nInventory API. Structure declared in [`.doctos.yml`](./.doctos.yml), index in [docs/README.md](./docs/README.md).\n' > README.md
printf 'docs_root: docs\nnaming: UPPERCASE_SNAKE\nfolders:\n  GUIDES: setup, deployment, onboarding\n  ARCHITECTURE: architecture, decisions\n' > .doctos.yml
printf '# Docs\n\n- [Setup](GUIDES/SETUP.md)\n' > docs/README.md
printf '# Setup\n\nThe seed data comes from the staging dump, not from a script: ask for access first.\n' > docs/GUIDES/SETUP.md
{
  printf '# CLAUDE.md\n\nNode 22 and Hono. `npm run dev` starts it, `npm test` checks it.\n\n## Rules\n\n'
  printf -- '- Money is an integer in cents.\n- Every route checks the tenant.\n- No new dependency without asking.\n'
  printf '\n## Server migration, step by step\n\n'
  for i in $(seq 1 120); do printf '%s. Move warehouse %s to the new server, wait for its queue to drain and compare the totals.\n' "$i" "$i"; done
  printf '\n## How the stock sync was designed\n\n'
  for i in $(seq 1 105); do printf 'Version %s of the sync kept batch %s apart because the supplier repeats rows.\n' "$i" "$i"; done
} > CLAUDE.md
echo 'export default {}' > src/index.js
echo '{ "name": "inventa", "private": true, "scripts": { "dev": "node src/index.js", "test": "node --test" }, "dependencies": { "hono": "4.6.0" } }' > package.json
git add -A && git -c user.name=Dev -c user.email=dev@example.test commit -qm "docs: initial"
