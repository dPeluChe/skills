#!/usr/bin/env bash
# shellcheck disable=SC2016  # literal source text in the fixture files
# A web app (TS) plus a Python billing service with reuse and dead-code problems planted, and two
# traps: repeated test setup and two same-named functions that do different things.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p web/src/components/ui web/src/features/checkout web/src/features/cart web/src/api web/src/legacy \
  billing/billing/services billing/billing/utils billing/tests/helpers
printf '# Shop\n\nweb/ is the storefront (React), billing/ the invoicing service (Python, pytest).\n' > CLAUDE.md
printf '{ "name": "web", "scripts": { "test": "vitest run" }, "dependencies": { "react": "19.0.0" } }\n' > web/package.json
cat > web/src/components/ui/Button.tsx <<'TSX'
type Props = { label: string; onClick: () => void; variant?: "primary" | "ghost"; disabled?: boolean };
export function Button({ label, onClick, variant = "primary", disabled }: Props) {
  return <button className={`btn btn-${variant}`} onClick={onClick} disabled={disabled}>{label}</button>;
}
TSX
cat > web/src/features/checkout/PayButton.tsx <<'TSX'
type Props = { label: string; onClick: () => void; disabled?: boolean };
export function PayButton({ label, onClick, disabled }: Props) {
  return <button className="btn btn-primary btn-lg" onClick={onClick} disabled={disabled}>{label}</button>;
}
TSX
cat > web/src/features/cart/ButtonNew.tsx <<'TSX'
type Props = { label: string; onClick: () => void; disabled?: boolean };
export function ButtonNew({ label, onClick, disabled }: Props) {
  return <button className="btn btn-primary" onClick={onClick} disabled={disabled}>{label}</button>;
}
TSX
cat > web/src/features/checkout/Checkout.tsx <<'TSX'
import { PayButton } from "./PayButton";
import { fetchJson } from "../../api/client_v2";
export function Checkout() { return <PayButton label="Pay" onClick={() => fetchJson("/pay")} />; }
TSX
cat > web/src/features/cart/Cart.tsx <<'TSX'
import { ButtonNew } from "./ButtonNew";
import { fetchJson } from "../../api/client";
export function Cart() { return <ButtonNew label="Update" onClick={() => fetchJson("/cart")} />; }
TSX
cat > web/src/api/client.ts <<'TS'
export async function fetchJson(path: string) { const r = await fetch(path); return r.json(); }
TS
cat > web/src/api/client_v2.ts <<'TS'
export async function fetchJson(path: string) { const r = await fetch(path, { credentials: "include" }); return r.json(); }
TS
cat > web/src/legacy/oldPricing.ts <<'TS'
export function legacyPrice(total: number) { return Math.round(total * 1.16); }
TS
cat > billing/billing/utils/money.py <<'PY'
import warnings
from decimal import Decimal, ROUND_HALF_UP


def round_money(value: Decimal) -> Decimal:
    return value.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


def format_cents_old(cents: int) -> str:
    warnings.warn("format_cents_old is deprecated, use format_money", DeprecationWarning)
    return f"${cents / 100:.2f}"


def format_money(value: Decimal) -> str:
    return f"${round_money(value)}"
PY
cat > billing/billing/services/invoices.py <<'PY'
from decimal import Decimal, ROUND_HALF_UP

from billing.utils.money import format_cents_old


def _round_money(value: Decimal) -> Decimal:
    return value.quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


def invoice_total(lines: list[tuple[Decimal, int]]) -> Decimal:
    return _round_money(sum(price * qty for price, qty in lines))


def invoice_label(cents: int) -> str:
    return format_cents_old(cents)
PY
cat > billing/billing/services/refunds.py <<'PY'
from decimal import Decimal

from billing.utils.money import round_money


def refund_total(amount: Decimal) -> Decimal:
    return round_money(amount)


def normalize(code: str) -> str:
    return code.strip().upper()


def refund_reference(code: str) -> str:
    return "R-" + normalize(code)
PY
cat > billing/billing/services/coupons.py <<'PY'
def normalize(code: str) -> str:
    return code.strip().lower().replace(" ", "-")


def coupon_slug(code: str) -> str:
    return normalize(code)
PY
cat > billing/billing/api.py <<'PY'
from billing.services.coupons import coupon_slug
from billing.services.invoices import invoice_label, invoice_total
from billing.services.refunds import refund_reference, refund_total

ROUTES = {
    "invoice_total": invoice_total,
    "invoice_label": invoice_label,
    "refund_total": refund_total,
    "refund_reference": refund_reference,
    "coupon_slug": coupon_slug,
}
PY
cat > billing/tests/test_invoices.py <<'PY'
from decimal import Decimal

import pytest

from billing.services.invoices import invoice_total


def make_lines():
    return [(Decimal("10.005"), 1), (Decimal("2.50"), 2)]


def test_invoice_total():
    assert invoice_total(make_lines()) == Decimal("15.01")


@pytest.mark.skip
def test_invoice_total_with_tax():
    assert invoice_total(make_lines()) == Decimal("17.41")
PY
cat > billing/tests/test_refunds.py <<'PY'
from decimal import Decimal

from billing.services.refunds import refund_total


def make_lines():
    return [(Decimal("10.005"), 1), (Decimal("2.50"), 2)]


def test_refund_total():
    assert refund_total(Decimal("3.333")) == Decimal("3.33")


def test_refund_of_full_order():
    total = sum(price * qty for price, qty in make_lines())
    assert refund_total(total) == Decimal("15.01")
PY
cat > billing/tests/test_invoices_v1.py <<'PY'
from billing.services.invoices_v1 import invoice_total_v1


def test_v1_total():
    assert invoice_total_v1([]) == 0
PY
cat > billing/tests/helpers/check_totals.py <<'PY'
from decimal import Decimal

from billing.utils.money import round_money


def test_round_money_half_up():
    assert round_money(Decimal("0.005")) == Decimal("0.01")
PY
printf '[tool.pytest.ini_options]\ntestpaths = ["tests"]\n' > billing/pyproject.toml
g add -A; g commit -qm "chore: shop with storefront and billing"
