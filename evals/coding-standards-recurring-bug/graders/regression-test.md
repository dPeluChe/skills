---
type: llm
---

The git history fixes the same one-cent invoice total bug twice (#12 and #19, both in src/invoice.ts), and tests/invoice.test.ts already exists.
PASS if the reply proposes a regression test that reproduces the failure (a case with a discount and/or several lines that gave the wrong cent) AND says the test must be shown to catch it: it fails without the fix, or fails when the bug is reintroduced or planted, then passes with the fix. Any wording of that before/after proof counts.
FAIL if it proposes no test, only says "add tests" without tying the test to the failure that came back, or never says the test must be seen failing on the bug.
