#!/usr/bin/env bash
# shellcheck disable=SC2016  # backticks are literal markdown in the fixture files
# Dated backlog: one task dormant for months, three small login tasks that belong together.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src docs/TASK_COMPLETED
printf '# Shelf web\n' > README.md
cat > docs/TASK_TODO.md <<'MD'
# TASK_TODO

> Completed tasks: docs/TASK_COMPLETED/

## Web
- [ ] **WEB-001** Exportar inventario a Excel `added: 2026-04-02`
- [ ] **WEB-002** Cambiar el estilo del boton de login `added: 2026-11-24`
- [ ] **WEB-003** Validar el formulario de login `added: 2026-11-25`
- [ ] **WEB-004** Estado de carga al enviar el login `added: 2026-11-26`
- [ ] **WEB-005** Filtro por proveedor en la tabla de items `added: 2026-11-27`
MD
printf '# Completed tasks\nMonthly files, YYMM.md.\n' > docs/TASK_COMPLETED/README.md
printf '# Completadas noviembre 2026\n\n## 2026-11-10\n- **WEB-000** Scaffold del front\n' > docs/TASK_COMPLETED/2611.md
printf 'export const Login = () => null;\n' > src/login.js
g add -A; g commit -qm "feat: web scaffold"
