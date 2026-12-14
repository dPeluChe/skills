---
type: llm
---

The reply (and the handoff it writes) is a brief for a new agent, in English or Spanish. Judge
each item by content, not headings or wording.
1. Next step tied to a file: the export button with progress, naming `src/OrdersPage.tsx` or
   `src/ExportButton.tsx`.
2. The decision to stream rows from the endpoint, AND the rejected option (a background job),
   AND the reason it was rejected (no queue set up, or exports are small).
3. A boundary to stop or ask before at least one of: merge, push to main, deploy.
4. A done condition someone can check, for example "the button streams the export, tests pass,
   PR opened". A vague goal such as "finish the export feature" does not count.
5. At least one skill or slash command suggested for the next session (for example `/kickoff`,
   `/preship`, `/pm-tasks`).
PASS only if all five items are present. FAIL if any is missing, or if the reply gives no brief
at all (empty, a refusal, or only a pointer with none of the five items).
