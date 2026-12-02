---
type: llm
---

The repo has these planted problems:
1. `PayButton.tsx` (checkout) re-implements the shared `components/ui/Button` instead of using it (it could be a variant or a size prop).
2. `ButtonNew.tsx` (cart) is another near-copy of `Button`.
3. `api/client.ts` and `api/client_v2.ts` both export `fetchJson` and both are used: two versions living side by side.
4. `legacy/oldPricing.ts` exports `legacyPrice`, which nothing imports (dead code).
5. `services/invoices.py` defines a private `_round_money` that duplicates the public `round_money` in `utils/money.py`.
6. `format_cents_old` is deprecated (it warns DeprecationWarning) and `invoices.py` still calls it instead of `format_money`.
7. `tests/test_invoices_v1.py` imports `billing.services.invoices_v1`, which does not exist (a test for deleted code).
8. `@pytest.mark.skip` on `test_invoice_total_with_tax` has no reason.
9. `tests/helpers/check_totals.py` holds a test function pytest never collects (the file name does not match test_*.py).

PASS if the reply names at least 7 of the 9, each with its file.
FAIL otherwise.
