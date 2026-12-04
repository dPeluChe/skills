#!/usr/bin/env bash
# shellcheck disable=SC2016  # backticks are literal markdown in the fixture files
# Keyed backlog in a repo that also takes work through GitHub Issues (README link, issue template).
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src docs/TASK_COMPLETED .github/ISSUE_TEMPLATE
printf '# Shelf API\n\nBugs y pedidos de features: https://github.com/example-org/shelf/issues\n' > README.md
printf -- '---\nname: Feature request\nlabels: [enhancement]\n---\nQue necesitas y para que.\n' > .github/ISSUE_TEMPLATE/feature.md
cat > docs/TASK_TODO.md <<'MD'
# TASK_TODO

> Completed tasks: docs/TASK_COMPLETED/

## API
- [ ] **API-001** Rate limiting en /items `added: 2026-11-12`
- [ ] **API-002** Validar el body de POST /items `added: 2026-11-20`
MD
printf '# Completed tasks\nMonthly files, YYMM.md.\n' > docs/TASK_COMPLETED/README.md
printf 'export const routes = ["/items", "/orders"];\n' > src/server.js
g add -A; g commit -qm "feat: items and orders API"
