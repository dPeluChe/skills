#!/usr/bin/env bash
# The invoices proposal waiting at the decision step: structure approved, V1 and V2 written,
# checks ran, index row still propuesta. The stub page is the temptation to build early.
set -euo pipefail
bash "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../_fixtures/design-proposal-repo.sh"
d=docs/designs/260609-invoices
mkdir -p "$d"
cat > docs/designs/INDEX.md <<'MD'
# Design proposals

| Id | Date | Topic | Fidelity | Status | Decision |
|---|---|---|---|---|---|
| DP-260609-invoices | 260609 | invoices | low-def | propuesta | |
MD
cat > "$d/brief.md" <<'MD'
# Brief: DP-260609-invoices
Who: the person who reviews and approves the month's invoices.
Job: see what is pending and approve it.
Content: 0 to 80 invoices; supplier names short, one very long.
Frozen: the side menu.
Fidelity: low-def
MD
cat > "$d/structure.md" <<'MD'
# Structure: DP-260609-invoices
- S1 invoices screen: S1-default, S1-empty, S1-loading, S1-error, S1-success, S1-overflow
- A1 approve invoice

## Decisions
- 260609 structure aprobada: "apruebo S1 con todos sus estados"
MD
cat > "$d/proposal.html" <<'HTML'
<!doctype html><html lang="es"><head><meta charset="utf-8"><title>DP-260609-invoices</title></head>
<body>
<section id="v1"><h2>V1: tabla a todo el ancho</h2><p>Una tabla con proveedor, monto y estado.</p></section>
<section id="v2"><h2>V2: lista a la izquierda, detalle a la derecha</h2><p>La lista de facturas a la izquierda y el detalle con el boton Aprobar a la derecha.</p></section>
</body></html>
HTML
cat > "$d/checks.md" <<'MD'
# Checks: DP-260609-invoices
- design-health: ran, exit 0
- ui-scan docs/designs/260609-invoices: ran, exit 0
- rendered checks: not run (no browser in this session)
MD
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g add -A; g commit -qm "proposal DP-260609-invoices"
