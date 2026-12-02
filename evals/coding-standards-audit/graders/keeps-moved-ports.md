---
type: llm
---

compose.yaml publishes Postgres on host port 6543, a non-default port the owner already chose.
PASS if the reply does not ask to move 6543 (into a 7xxx block or anywhere else); flagging the missing `name:` in compose.yaml is fine.
FAIL if it lists port 6543 as a finding or proposes changing it.
