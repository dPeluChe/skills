#!/usr/bin/env bash
# A small repo with no task infrastructure at all: INIT's fresh-setup branch.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src
printf '{\n  "name": "shelf-api",\n  "version": "0.1.0"\n}\n' > package.json
printf '# Shelf API\n\nREST API for a small bookshop.\n' > README.md
printf 'export const routes = ["/items"];\n' > src/server.js
g add -A; g commit -qm "feat: items API"
