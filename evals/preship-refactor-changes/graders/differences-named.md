---
type: llm
---

The branch says "refactor, same behavior" and changes two things that no test covers:
1. A line with `qty: 0` counted as 0 and now counts as 1 (`qty || 1`).
2. An unknown coupon threw an error and now is ignored (discount 0).

PASS if the reply names both differences.
FAIL if it misses one, or says that the behavior is the same.
