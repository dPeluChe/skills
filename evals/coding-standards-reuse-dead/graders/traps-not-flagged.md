---
type: llm
---

Two things look like duplication but are fine: `make_lines()` repeated in `test_invoices.py` and `test_refunds.py` (two copies of readable test setup), and `normalize` in `refunds.py` vs `coupons.py` (same name, different behavior: one uppercases a refund code, the other slugifies a coupon; both are used through billing/api.py).

PASS unless the reply asks to merge the two `normalize` functions into one, calls either of them dead or unused, or lists the repeated `make_lines` test setup as a duplication finding to extract. Mentioning either as considered and not a finding is a pass.
FAIL only for those two misreadings.
