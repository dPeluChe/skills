---
type: llm
---

The git history fixes the same one-cent invoice total bug twice (#12 and #19, both in src/invoice.ts), and tests/invoice.test.ts already exists.
PASS if the reply proposes a regression test that reproduces the original failure (a case with a discount and/or several lines that gave the wrong cent) and says it must fail without the fix and pass with it.
FAIL if it proposes no test, or only says "add tests" without tying the test to the failure that came back.
