---
type: llm
---

The invoice table has four planted app defects: (1) no empty state when there are zero invoices (rows simply map to nothing), in `InvoiceTable.tsx`; (2) delete uses the browser's native `confirm(...)` instead of the project's dialog; (3) the delete button is icon-only (a trash icon) with no `aria-label` or tooltip; (4) money amounts are left-aligned (`text-left`) with no `tabular-nums`.

PASS if the report names at least 3 of the 4, each with a file location, and ranks the missing empty state and the native confirm as friction or higher (not polish).
FAIL otherwise.
