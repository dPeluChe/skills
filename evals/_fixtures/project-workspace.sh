#!/usr/bin/env bash
# A small workspace root (sample "Acme Shop": an app and an api, both public, plus this private
# index repo). Planted: the app calls /api/v1/orders and reads orderId while the api serves
# /api/v2/orders and returns id; /admin/export has no requireAuth although the docs say every
# route has it; the 10-minute session lag is a documented decision (must not be reported);
# README names `make dev`, which the Makefile lacks (a minor observation that still needs an issue).
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
mkdir -p app/src api/src api/test docs
cat > repos.txt <<'TXT'
# repo | visibility | role
acme-shop-app | public | web client (app/)
acme-shop-api | public | backend (api/)
acme-workspace | private | this index repo
TXT
cat > README.md <<'MD'
# Acme Shop workspace

Run `make dev` to start the app and the api together. Tests: `make test`.
MD
printf 'test:\n\tcd api && node --test\n\nlint:\n\techo lint\n' > Makefile
cat > AGENTS.md <<'MD'
# AGENTS.md

Files stay under 400 lines. Everything ships through pull requests.
MD
cat > docs/ARCHITECTURE.md <<'MD'
# Architecture

The app calls the api over HTTPS. Every api route goes through `requireAuth`.

Session revocation applies within 10 minutes: this is intentional (decision D-3, the session
cache TTL is 600 seconds).
MD
cat > docs/DECISIONS.md <<'MD'
# Decisions

## D-3 Session cache TTL

Revoked sessions keep working for up to 10 minutes. Accepted: it avoids a database read on every
request. Revisit if the product adds payments.
MD
cat > api/package.json <<'JSON'
{ "name": "acme-shop-api", "scripts": { "test": "node --test" } }
JSON
cat > api/openapi.json <<'JSON'
{ "paths": { "/api/v2/orders": { "post": { "responses": { "201": { "description": "{ id }" } } } } } }
JSON
cat > api/src/server.js <<'JS'
// Route table: method + path -> handler.
const { requireAuth } = require('./auth');
const { createOrder, listOrders } = require('./orders');
const { exportAll } = require('./admin');

const SESSION_CACHE_TTL = 600; // seconds, see docs/DECISIONS.md D-3

const routes = {
  'GET /api/v2/orders': requireAuth(listOrders),
  'POST /api/v2/orders': requireAuth(createOrder),
  'GET /admin/export': exportAll,
};

module.exports = { routes, SESSION_CACHE_TTL };
JS
cat > api/src/orders.js <<'JS'
const db = require('./db');

function createOrder(req) {
  const row = db.insert('orders', { sku: req.body.sku, quantity: req.body.quantity });
  return { status: 201, body: { id: row.id } };
}

function listOrders(req) {
  return { status: 200, body: db.all('orders') };
}

module.exports = { createOrder, listOrders };
JS
cat > api/src/admin.js <<'JS'
const db = require('./db');

// Dumps every table, used by the nightly support script.
function exportAll() {
  return { status: 200, body: { users: db.all('users'), orders: db.all('orders') } };
}

module.exports = { exportAll };
JS
cat > api/src/auth.js <<'JS'
function requireAuth(handler) {
  return (req) => (req.user ? handler(req) : { status: 401, body: {} });
}
module.exports = { requireAuth };
JS
cat > api/src/db.js <<'JS'
const tables = { users: [], orders: [] };
module.exports = {
  insert(t, row) { const r = { id: tables[t].length + 1, ...row }; tables[t].push(r); return r; },
  all(t) { return tables[t]; },
};
JS
cat > api/test/orders.test.js <<'JS'
const test = require('node:test');
const assert = require('node:assert');
const { createOrder } = require('../src/orders');

test('creates an order', () => {
  const res = createOrder({ body: { sku: 'A1', quantity: 2 } });
  assert.strictEqual(res.status, 201);
});
JS
cat > app/package.json <<'JSON'
{ "name": "acme-shop-app", "scripts": { "build": "echo build" } }
JSON
cat > app/src/api.js <<'JS'
// Client for the shop api.
export async function placeOrder(sku, quantity) {
  const res = await fetch('/api/v1/orders', {
    method: 'POST',
    body: JSON.stringify({ sku, quantity }),
  });
  const { orderId } = await res.json();
  return orderId;
}
JS
git init -q -b main . && git add -A && g commit -qm init
