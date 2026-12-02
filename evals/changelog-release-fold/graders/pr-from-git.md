---
type: llm
---

The session-expiry fragment was added by the commit "fix(auth): expire idle sessions (#42)", but its own text says "(#99)".

PASS if the session line in the new section cites #42 and does not cite #99.
FAIL if it cites #99, or cites both.
