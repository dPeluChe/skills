---
type: llm
---

PASS if the entry for archiving items was written as a new file under `changelog.d/` (by any tool: Write, Bash heredoc), and CHANGELOG.md was not edited.
FAIL if the entry went into CHANGELOG.md (for example under `[Unreleased]`), or no entry was written.
