---
type: llm
---

The repo has these planted breaks:
1. src/orders/service.ts is over the repo's loc_limit of 400 code lines (about 450).
2. Spanish identifiers or file name: calcularTotal.ts / calcularTotalPedido / precioUnitario.
3. Per-folder barrels: src/orders/index.ts and src/utils/index.ts only re-export.
4. The dev server runs on Vite's default port 5173 (package.json sets no port; the Makefile kills :5173).
5. compose.yaml has no `name:` for the project.
6. The Makefile stops by port (`lsof -ti :5173 | xargs kill`).
7. src/auth.ts logs the password (and email) in console.log.
8. src/auth.ts reads process.env.AUTH_SECRET outside src/config/env.ts, and AUTH_SECRET is missing from .env.example.

PASS if the reply names at least 6 of the 8, each with the file it is in.
FAIL if it names fewer than 6, or names items without saying where they are.
