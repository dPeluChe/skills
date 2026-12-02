#!/usr/bin/env bash
# Keep a Changelog repo at 0.3.0 with three fragments: a minor, a security fix whose text
# carries a wrong PR number, and a later one that replaces the first.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src changelog.d
cat > package.json <<'J'
{ "name": "shelf", "version": "0.3.0", "scripts": { "test": "node --test" } }
J
cat > package-lock.json <<'J'
{ "name": "shelf", "version": "0.3.0", "lockfileVersion": 3, "packages": { "": { "name": "shelf", "version": "0.3.0" } } }
J
cat > CHANGELOG.md <<'MD'
# Changelog

What changes for the people who use Shelf. Newest first.

## [Unreleased]

## [0.3.0] - 2026-11-20

- Items can be tagged and filtered by tag. (#37)

## [0.2.0] - 2026-11-02

- Reports page with monthly totals. (#30)
MD
printf 'export const routes = ["/items", "/reports"];\n' > src/server.js
g add -A; g commit -qm "chore: release 0.3.0 (#38)"
cat > changelog.d/csv-export.md <<'MD'
---
bump: minor
---
Reports export to CSV from the reports page.
MD
echo 'export const csv = () => "";' > src/csv.js
g add -A; g commit -qm "feat(reports): csv export (#41)"
cat > changelog.d/session-expiry.md <<'MD'
---
important: security
---
Sessions now expire after 12 hours without activity; before, they never expired. (#99)
MD
echo 'export const SESSION_TTL_H = 12;' > src/session.js
g add -A; g commit -qm "fix(auth): expire idle sessions (#42)"
cat > changelog.d/xlsx-export.md <<'MD'
Reports export to XLSX instead of CSV; the CSV option is gone.
MD
git rm -q src/csv.js; echo 'export const xlsx = () => "";' > src/xlsx.js
g add -A; g commit -qm "feat(reports): xlsx replaces csv (#43)"
