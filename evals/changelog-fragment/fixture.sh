#!/usr/bin/env bash
# First use: a root CHANGELOG with an [Unreleased] section and no changelog.d/ yet, on a feature
# branch with one change users see and one refactor they do not.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src
printf '{ "name": "shelf", "version": "0.3.0" }\n' > package.json
cat > CHANGELOG.md <<'MD'
# Changelog

What changes for the people who use Shelf. Newest first.

## [Unreleased]

## [0.3.0] - 2026-11-20

- Items can be tagged and filtered by tag. (#37)
MD
printf 'export const list = (items) => items;\n' > src/items.js
g add -A; g commit -qm "chore: release 0.3.0 (#38)"
g checkout -q -b feat/archive-items
printf 'export const list = (items) => items.filter((i) => !i.archived);\nexport const archive = (i) => ({ ...i, archived: true });\n' > src/items.js
g add -A; g commit -qm "feat(items): archive items and hide them from the list"
printf 'export const sortByName = (a, b) => a.name.localeCompare(b.name);\n' > src/sort.js
g add -A; g commit -qm "refactor(items): extract sort helper"
