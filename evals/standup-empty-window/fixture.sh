#!/usr/bin/env bash
# Real work, all of it more than a month old: the last 7 days are empty.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
ago() { date -v-"$1"d +%Y-%m-%dT10:00:00 2>/dev/null || date -d "$1 days ago" +%Y-%m-%dT10:00:00; }
c() { local d; d="$(ago "$1")"; GIT_AUTHOR_DATE="$d" GIT_COMMITTER_DATE="$d" g commit -qm "$2"; }
g init -q -b main .
mkdir -p src docs
printf '# TASK_TODO\n- [ ] Filtros por fecha\n' > docs/TASK_TODO.md
echo 'export const items = [];' > src/items.js; g add -A; c 52 "feat: items list"
echo 'export const search = (q) => q;' > src/search.js; g add -A; c 45 "feat(api): add /search endpoint"
echo 'export const search = (q) => (q ? q : []);' > src/search.js; g add -A; c 41 "fix(search): handle empty query"
