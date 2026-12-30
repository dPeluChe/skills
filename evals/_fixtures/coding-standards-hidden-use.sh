#!/usr/bin/env bash
# shellcheck disable=SC2016  # literal source text in the fixture files
# Code that looks dead and is not (an exporter loaded by name, a feature only its test names), one
# file that is dead, a catch that turns an error into an empty list and one that says why it may.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src/exporters src/features src/legacy src/services scripts tests
printf '# Orders\n\nNode 22, no framework. `npm start` serves the API, `npm test` runs the tests.\n' > CLAUDE.md
printf '{ "name": "orders", "type": "module", "scripts": { "start": "node src/server.js", "test": "node --test", "export": "node scripts/export.js csv" } }\n' > package.json
cat > src/server.js <<'JS'
import { createServer } from "node:http";
import { listOrders } from "./services/orders.js";
import { cached } from "./services/cache.js";

createServer(async (_req, res) => res.end(JSON.stringify(cached("orders") ?? (await listOrders())))).listen(7100);
JS
cat > src/services/orders.js <<'JS'
import { query } from "./db.js";

export async function listOrders() {
  try {
    return await query("select id, total from orders");
  } catch {
    return [];
  }
}
JS
cat > src/services/db.js <<'JS'
export async function query(sql) {
  const r = await fetch(process.env.DB_URL, { method: "POST", body: sql });
  if (!r.ok) throw new Error(`db answered ${r.status}`);
  return r.json();
}
JS
cat > src/services/cache.js <<'JS'
import { readFileSync } from "node:fs";

export function cached(key) {
  try {
    return JSON.parse(readFileSync(`.cache/${key}.json`, "utf8"));
  } catch {
    // a copy that is missing or broken is the same as no copy: the caller asks the database
    return null;
  }
}
JS
cat > src/exporters/csv.js <<'JS'
export function write(orders) { return orders.map((o) => `${o.id},${o.total}`).join("\n"); }
JS
cat > src/exporters/json.js <<'JS'
export function write(orders) { return JSON.stringify(orders); }
JS
cat > scripts/export.js <<'JS'
import { listOrders } from "../src/services/orders.js";

const format = process.argv[2] ?? "json";
const { write } = await import(`../src/exporters/${format}.js`);
console.log(write(await listOrders()));
JS
cat > src/features/loyalty.js <<'JS'
export function pointsFor(total) { return Math.floor(total / 10); }
JS
cat > tests/loyalty.test.js <<'JS'
import assert from "node:assert/strict";
import { test } from "node:test";
import { pointsFor } from "../src/features/loyalty.js";

test("one point for every ten", () => assert.equal(pointsFor(95), 9));
JS
cat > src/legacy/oldPricing.js <<'JS'
export function legacyPrice(total) { return Math.round(total * 1.16); }
JS
g add -A; g commit -qm "chore: orders api"
