---
important: security
---
The SessionStart notice no longer prints the text of the remote `VERSION` file: anything that is not a bare version (`1.2.3`) falls back to "skills clone is N commit(s) behind origin/main", so a remote cannot put text into the agent's context.
