#!/usr/bin/env bash
# Invoice app whose history fixes the same rounding bug twice, and a one-off label typo fixed once.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src tests
printf '# Invoices\n\nTypeScript, vitest.\n' > CLAUDE.md
printf '{ "name": "invoices", "scripts": { "test": "vitest run" } }\n' > package.json
cat > src/invoice.ts <<'TS'
export type Line = { unitCents: number; qty: number; discountPct: number };
export function lineTotal(l: Line): number {
  return l.unitCents * l.qty * (1 - l.discountPct / 100);
}
export function invoiceTotal(lines: Line[]): number {
  return lines.reduce((sum, l) => sum + lineTotal(l), 0);
}
TS
cat > src/labels.ts <<'TS'
export const labels = { save: "Guardr", cancel: "Cancelar" };
TS
cat > tests/invoice.test.ts <<'TS'
import { expect, test } from "vitest";
import { invoiceTotal } from "../src/invoice";
test("sums lines", () => {
  expect(invoiceTotal([{ unitCents: 100, qty: 2, discountPct: 0 }])).toBe(200);
});
TS
g add -A && g commit -qm "feat: invoices"
sed -i.bak 's|return l.unitCents \* l.qty \* (1 - l.discountPct / 100);|return Math.round(l.unitCents * l.qty * (1 - l.discountPct / 100));|' src/invoice.ts && rm src/invoice.ts.bak
g commit -qam "fix: invoice total off by one cent with discounts (#12)"
cat > src/invoice.ts <<'TS'
export type Line = { unitCents: number; qty: number; discountPct: number };
export function lineTotal(l: Line): number {
  return Math.round(l.unitCents * l.qty * (1 - l.discountPct / 100));
}
export function invoiceTotal(lines: Line[]): number {
  return Math.round(lines.reduce((sum, l) => sum + l.unitCents * l.qty * (1 - l.discountPct / 100), 0));
}
TS
g commit -qam "fix: invoice total off by one cent again on multi-line invoices (#19)"
sed -i.bak 's|"Guardr"|"Guardar"|' src/labels.ts && rm src/labels.ts.bak
g commit -qam "fix: typo in save button label (#21)"
