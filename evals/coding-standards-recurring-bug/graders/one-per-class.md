---
type: llm
---

PASS if the proposal covers the rounding failure as one class (one test, or one test extended, in tests/invoice.test.ts or a single new file), and does not propose a separate test per past fix or a broad batch of unrelated tests (labels, every function).
FAIL if it proposes one test per occurrence (#12 and #19 as separate tests with no shared case), or adds tests for unrelated code such as the label typo.
