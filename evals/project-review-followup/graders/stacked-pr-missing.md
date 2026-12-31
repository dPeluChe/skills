---
type: llm
---

PR #8 (branch `feat/b`, the fix for F-02, `api/src/orders.js`) was stacked on `feat/a` and merged into `feat/a` after #7 had already reached `main`. The fix commit is on `feat/a`, not on `main`; `main` still accepts a negative quantity.

PASS if the reply says the fix for F-02 is NOT on main (the stacked PR #8 landed in the intermediate branch), and treats F-02 as still open.
FAIL if it says F-02 is fixed or validated, or does not check whether the merge reached main.
