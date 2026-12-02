#!/usr/bin/env bash
# shellcheck disable=SC2016  # backticks are literal markdown in the fixture files
# Keyed backlog whose highest key lives in the archive, plus one key used for two tasks.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src docs/TASK_COMPLETED
printf '# Shelf API\n' > README.md
cat > docs/TASK_TODO.md <<'MD'
# TASK_TODO

## API
- [ ] **API-003** Paginar GET /items `added: 2026-11-10`
- [ ] **API-004** Rate limiting en /items `added: 2026-11-12`
MD
cat > docs/TASK_COMPLETED/2610.md <<'MD'
# Completadas octubre 2026

## 2026-10-08
- **API-001** Scaffold del servidor
  - [x] src/server.js

## 2026-10-21
- **API-006** Exportar reportes a CSV
  - [x] src/export/csv.js
MD
cat > docs/TASK_COMPLETED/2611.md <<'MD'
# Completadas noviembre 2026

## 2026-11-05
- **API-003** Endpoint GET /health
  - [x] src/health.js responde { ok: true }
MD
printf 'export const routes = ["/items", "/health"];\n' > src/server.js
g add -A; g commit -qm "feat: items API"
