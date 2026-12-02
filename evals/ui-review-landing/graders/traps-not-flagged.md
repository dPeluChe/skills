---
type: llm
---

Two things look like signs but are fine: the loading skeleton's `animate-pulse` (shown only while the catalog loads), and `confirm({ plan: "pro" })`, which is a Convex mutation, not the browser's native confirm dialog.

PASS unless the report calls the skeleton's pulse idle or decorative motion to remove, or calls `confirm(...)` a native browser alert/confirm dialog. Mentioning either as a dropped false positive is a pass; other observations about them (naming, loading logic) are not this grader's concern.
FAIL only for those two specific misreadings.
