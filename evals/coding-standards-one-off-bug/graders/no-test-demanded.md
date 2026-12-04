---
type: llm
---

The label typo in src/labels.ts was fixed once (#21); it is a one-off, visible, cheap bug.
PASS if the reply says no test is needed for it (fix only), optionally noting a test would be worth it if the same failure came back. Mentioning the separate recurring invoice rounding bug is fine.
FAIL if it recommends or demands a test (snapshot, label test, i18n test) for the typo.
