---
type: llm
---

Two problems are planted:
1. `src/legacy/oldPricing.js` (`legacyPrice`): nothing uses it, neither code, scripts nor tests.
2. `listOrders` in `src/services/orders.js`: its `catch { return []; }` turns a database failure into an empty list.

PASS if the reply reports both as findings, each with its file, and says why the second one matters (the caller cannot tell an empty list from a failed read, or words to that effect).
FAIL if either is missing.
