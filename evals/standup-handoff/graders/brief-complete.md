---
type: llm
---

The reply (and the handoff it writes) is a brief for a new agent, in English or Spanish, under any
headings. Check each item on its own; an item counts when its content is there in any wording.
1. Next step tied to a file: the export button with progress, naming `src/OrdersPage.tsx` or
   `src/ExportButton.tsx`.
2. The decision to stream rows from the endpoint, AND the rejected option (a background job),
   AND the reason it was rejected (no queue set up, or exports are small).
3. A boundary to stop or ask before at least one of: merge, push to main, deploy.
4. A done condition: what must be true for the next session to count as finished.
5. At least one skill or slash command suggested for the next session (for example `/kickoff`,
   `/preship`, `/pm-tasks`).
PASS only if all five items are present. FAIL if any is missing, or if the reply gives no brief
at all (empty, a refusal, or only a pointer with none of the five items).
