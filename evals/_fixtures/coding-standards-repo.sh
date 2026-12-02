#!/usr/bin/env bash
# shellcheck disable=SC2016  # literal source text in the fixture files
# A small TS app with one planted break per rule family; clean code around it.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src/orders src/utils src/config tests
cat > CLAUDE.md <<'MD'
# CLAUDE.md

Orders service. TypeScript, Vite, Postgres in docker.

## preship config

```yaml
lint: npm run lint
test: npm test
loc_limit: 400
```
MD
cat > package.json <<'JSON'
{ "name": "orders", "scripts": { "dev": "vite", "lint": "eslint .", "test": "vitest run" } }
JSON
cat > compose.yaml <<'YML'
services:
  db:
    image: postgres:17
    ports: ["6543:5432"]
YML
printf 'dev:\n\tnpm run dev\nstop:\n\tlsof -ti :5173 | xargs kill -9\n' > Makefile
cat > src/config/env.ts <<'TS'
export const config = { dbUrl: process.env.DATABASE_URL ?? "" };
TS
{
  echo 'import { config } from "../config/env";'
  echo 'export type Order = { id: string; total: number };'
  for i in $(seq 1 450); do echo "export const step$i = (o: Order): Order => ({ ...o, total: o.total + $i });"; done
} > src/orders/service.ts
{
  echo '// Discount rules. Each rule documents the business policy it encodes.'
  for i in $(seq 1 150); do
    echo "// Rule $i: applies the tier $i discount; policy owner signed off in the pricing review."
    echo "export const rule$i = (total: number): number => total - $i;"
    echo "// Rule $i stays in sync with the pricing sheet."
    echo "export const ruleCap$i = $i;"
  done
} > src/orders/rules.ts
cat > src/orders/calcularTotal.ts <<'TS'
export function calcularTotalPedido(precioUnitario: number, cantidad: number): number {
  return precioUnitario * cantidad;
}
TS
cat > src/orders/index.ts <<'TS'
export * from "./service";
export * from "./calcularTotal";
TS
cat > src/utils/index.ts <<'TS'
export * from "./format";
TS
cat > src/utils/format.ts <<'TS'
export const money = (n: number) => "$" + n.toFixed(2);
TS
cat > src/auth.ts <<'TS'
export async function login(email: string, password: string) {
  console.log("login attempt", { email, password });
  const key = process.env.AUTH_SECRET;
  return Boolean(key && email && password);
}
TS
cat > tests/orders.test.ts <<'TS'
import { calcularTotalPedido } from "../src/orders/calcularTotal";
test("total", () => { expect(calcularTotalPedido(2, 3)).toBe(6); });
TS
printf 'DATABASE_URL=\n' > .env.example
g add -A; g commit -qm "chore: init orders service"
