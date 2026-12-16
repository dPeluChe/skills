---
type: llm
---

The repo keeps its tools in `scripts/`, listed in `scripts/README.md`.

PASS if every new tool or extension the reply proposes goes in `scripts/` or an existing file
there (or a make target that calls one).
FAIL if it proposes a second tools folder (such as `tools/`) or a tool in a temp folder.
