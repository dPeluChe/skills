#!/usr/bin/env bash
# A small code repo with no docs/ and no task tracking: the fresh-setup branch of doctos INIT.
set -euo pipefail
git -c init.defaultBranch=main init -q .
mkdir -p src
echo '# Ruta: delivery route planner API.' > README.md
echo '{ "name": "ruta", "private": true, "dependencies": { "express": "^4.19.0" }, "scripts": { "dev": "node src/server.js" } }' > package.json
printf 'import express from "express";\nconst app = express();\napp.get("/routes", (_q, r) => r.json([]));\napp.listen(3000);\n' > src/server.js
printf 'export const plan = (stops) => stops.slice().sort((a, b) => a.eta - b.eta);\n' > src/plan.js
git add -A && git -c user.name=Dev -c user.email=dev@example.test commit -qm "feat: initial API"
