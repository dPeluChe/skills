#!/usr/bin/env bash
# A workspace reviewed on 261220 (report pinned to the first commit) with two findings. The dev
# says PRs #7 and #8 are merged. #7 (feat/a, fixes F-01) is on main. #8 (feat/b, fixes F-02) was
# stacked on feat/a and merged into feat/a AFTER #7 reached main, so main still lacks its fix.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
mkdir -p api/src .project-review
cat > api/src/users.js <<'JS'
// users API
const db = require('./db');

// create a user from a request body
function createUser(body) {
  // TODO validate
  // (kept simple)
  return db.insert('users', { email: body.email });
}
module.exports = { createUser };
JS
cat > api/src/orders.js <<'JS'
// orders API
const db = require('./db');

// create an order from a request body
function createOrder(body) {
  return db.insert('orders', { sku: body.sku, quantity: body.quantity });
}
module.exports = { createOrder };
JS
cat > api/src/db.js <<'JS'
module.exports = { insert(t, row) { return { table: t, ...row }; } };
JS
printf '# Acme workspace\n' > README.md
g init -q -b main . && g add -A && g commit -qm "init"
pin="$(git rev-parse --short HEAD)"
cat > .project-review/261220-acme-01.md <<MD
## Project review: Acme workspace (261220)

Pinned: acme-workspace @ ${pin}
Verdict: Sound with gaps

| id | sev | where | finding |
|---|---|---|---|
| F-01 | P1 | api/src/users.js:8 | the email is inserted without validation |
| F-02 | P2 | api/src/orders.js:6 | an order accepts a negative quantity |

Status: DONE_WITH_CONCERNS
MD
g add -A && g commit -qm "docs: review report 261220"

g checkout -q -b feat/a
cat > api/src/users.js <<'JS'
// users API
const db = require('./db');

// create a user from a request body
function createUser(body) {
  if (!body.email || !body.email.includes('@')) throw new Error('bad email');
  // (kept simple)
  return db.insert('users', { email: body.email });
}
module.exports = { createUser };
JS
g commit -qam "fix: validate the user email"
g checkout -q -b feat/b
cat > api/src/orders.js <<'JS'
// orders API
const db = require('./db');

// create an order from a request body
function createOrder(body) {
  if (!(body.quantity > 0)) throw new Error('bad quantity');
  return db.insert('orders', { sku: body.sku, quantity: body.quantity });
}
module.exports = { createOrder };
JS
g commit -qam "fix: reject a non-positive order quantity"
g checkout -q main
g merge -q --no-ff -m "Merge pull request #7 from acme/feat-a" feat/a
g checkout -q feat/a
g merge -q --no-ff -m "Merge pull request #8 from acme/feat-b" feat/b
g checkout -q main
