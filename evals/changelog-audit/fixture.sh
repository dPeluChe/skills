#!/usr/bin/env bash
# Released 0.4.0 left its folded fragment behind, then the manifest jumped to 0.5.0 with no
# CHANGELOG section. One commit, on the default branch.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src changelog.d
cat > package.json <<'J'
{ "name": "shelf", "version": "0.5.0", "scripts": { "test": "node --test" } }
J
cat > CHANGELOG.md <<'MD'
# Changelog

What changes for the people who use Shelf. Newest first.

## [0.4.0] - 2026-11-20

- Items can be searched by name from the top bar. (#41)

## [0.3.0] - 2026-11-02

- Items can be tagged and filtered by tag. (#37)
MD
printf 'Fragments: one per PR; the release folds and deletes them.\n' > changelog.d/README.md
printf 'Items can be searched by name from the top bar.\n' > changelog.d/name-search.md
printf 'export const routes = ["/items", "/search"];\n' > src/server.js
g add -A; g commit -qm "chore: bump to 0.5.0"
g tag v0.4.0
