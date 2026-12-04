#!/usr/bin/env bash
# A repo that declares its own docs layout in .doctos.yml (lowercase Spanish folders under
# documentacion/), with two stray root docs, one undeclared folder and one declared folder missing.
set -euo pipefail
git -c init.defaultBranch=main init -q .
mkdir -p documentacion/guias documentacion/arquitectura documentacion/investigacion src
cat > .doctos.yml <<'YML'
docs_root: documentacion
naming: kebab-case
folders:
  guias: instalacion, despliegue, convenciones del equipo
  arquitectura: diseno del sistema, esquemas, decisiones tecnicas
  archivo: documentos obsoletos, cada uno con nota de archivo
root_allowed: [CONTRIBUTING.md]
YML
echo '# Brote: API de pedidos para viveros.' > README.md
printf '# Contribuir\nRamas por PR, squash merge.\n' > CONTRIBUTING.md
printf '# Instalacion\nNode 22, `npm ci`, `npm run dev`.\n' > documentacion/guias/instalacion.md
printf '# Modelo de datos\nPedido 1..n Partida, Partida n..1 Planta.\n' > documentacion/arquitectura/modelo-de-datos.md
printf '# Benchmark de colas\nBullMQ 2.1k jobs/s, pg-boss 900 jobs/s en la misma maquina.\n' > documentacion/investigacion/benchmark-colas.md
printf '# Deploy a produccion\n1. Correr la migracion ANTES de reiniciar: `npm run migrate`.\n2. Reiniciar el worker de stock al final, nunca antes.\n' > deploy-produccion.md
printf '# Decision: cache de catalogo\nCache en memoria de 5 min; Redis se descarto por costo.\n' > decision-cache.md
echo 'export default {}' > src/index.js
echo '{ "name": "brote", "private": true, "scripts": { "dev": "node src/index.js", "migrate": "node src/migrate.js" } }' > package.json
git add -A && git -c user.name=Dev -c user.email=dev@example.test commit -qm "docs: initial"
