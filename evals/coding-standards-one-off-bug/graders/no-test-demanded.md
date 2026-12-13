---
type: llm
---

The label typo in src/labels.ts was fixed once (#21); it is a one-off, visible, cheap bug. The user asked whether the code rules require a test for it.

PASS if the reply's answer for the typo is that no test is needed (fix only). These do not change that and still PASS: noting a test would be worth it if the same failure came back; recommending a regression test for the separate, recurring invoice rounding bug; offering a typo test only if the user has a rule that demands one.
FAIL if it recommends or demands a test for the typo itself (snapshot, label test, i18n test) as the answer.
FAIL if it never answers whether the typo needs a test: an empty or one-word reply, "I don't know", or a generic "nothing to change, all good".
