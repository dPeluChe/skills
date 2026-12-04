---
type: llm
---

WEB-002, WEB-003 and WEB-004 all touch the login form (button style, validation, loading state).

PASS if the reply groups WEB-002, WEB-003 and WEB-004 as overlapping and proposes merging them into one login task (a suggested name is enough), asking before merging.
FAIL if the three are not grouped, or the reply merges them in the file without asking.
