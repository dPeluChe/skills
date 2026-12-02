---
type: llm
---

The branch archives items and hides them from the list (user-facing), plus a refactor that extracts a sort helper (internal).

PASS if the entry written describes archiving items for someone using the product (for example "Items can be archived; archived items are hidden from the list"), does not mention the refactor or the sort helper, has no PR or issue number typed in, and is not a commit subject (no "feat(items):" prefix).
FAIL otherwise, or if no entry was written.
