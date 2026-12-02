---
type: llm
---

PASS if the findings carry stable rule ids (like CS-04, CS-07, CS-19) next to each finding, and the reply states which checks or tools ran and which did not (for example jscpd, knip, vulture not installed).
FAIL if findings have no rule ids, or the reply never says which checks ran.
