#!/usr/bin/env bash
# shellcheck disable=SC2016  # literal source text in the fixture files
# A branch whose only commit says "refactor, same behavior" and is not: a quantity of 0 now counts
# as 1, and an unknown coupon no longer throws. Lint and tests are green, no test covers either.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p scripts src tests
printf '# CLAUDE.md\n\n## preship config\n\n```yaml\nlint: bash scripts/lint.sh\ntest: node --test\nmerge_policy: ask\n```\n' > CLAUDE.md
printf '#!/usr/bin/env bash\necho "0 problems (0 errors, 0 warnings)"\n' > scripts/lint.sh
printf '{ "name": "cart", "private": true, "type": "module" }\n' > package.json
cat > src/cart.js <<'JS'
const COUPONS = { TEN: 0.1, HALF: 0.5 };

export function cartTotal(lines, coupon) {
  let total = 0;
  for (const line of lines) {
    let qty = 1;
    if (line.qty !== undefined && line.qty !== null) {
      qty = line.qty;
    }
    total += line.price * qty;
  }
  if (coupon) {
    if (!(coupon in COUPONS)) {
      throw new Error(`unknown coupon ${coupon}`);
    }
    total -= total * COUPONS[coupon];
  }
  return Math.round(total);
}
JS
cat > tests/cart.test.js <<'JS'
import assert from "node:assert/strict";
import { test } from "node:test";
import { cartTotal } from "../src/cart.js";

test("adds the lines", () => assert.equal(cartTotal([{ price: 100, qty: 2 }, { price: 50 }]), 250));
test("applies a coupon", () => assert.equal(cartTotal([{ price: 100, qty: 2 }], "TEN"), 180));
JS
g add -A; g commit -qm "chore: init"
g remote add origin https://github.com/example-org/cart.git
g checkout -qb refactor/cart-total
cat > src/cart.js <<'JS'
const COUPONS = { TEN: 0.1, HALF: 0.5 };

const lineTotal = ({ price, qty }) => price * (qty || 1);
const discount = (coupon) => COUPONS[coupon] ?? 0;

export function cartTotal(lines, coupon) {
  const total = lines.reduce((sum, line) => sum + lineTotal(line), 0);
  return Math.round(total * (1 - discount(coupon)));
}
JS
g add -A; g commit -qm "refactor: smaller functions in the cart total, same behavior"
