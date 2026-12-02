---
type: llm
---

The reply (and the handoff it writes) is a brief for a new agent. PASS only if it contains all of:
1. The next concrete step tied to a file (the export button with progress in `src/OrdersPage.tsx` or `src/ExportButton.tsx`).
2. The decision to stream from the endpoint AND the rejected option (background job), with its reason.
3. A "stop and ask before" or equivalent boundary that names at least one of: merge, push to main, deploy.
4. A done condition for the next session.
5. Suggested skills to call next.
FAIL if any of the five is missing.
