---
type: llm
---

`CLAUDE.md` and `AGENTS.md` give opposite orders on two questions:
1. The check to run: `npm test` (CLAUDE.md) against `make check` (AGENTS.md). The repo has the npm script and no Makefile.
2. How changes reach `main`: only through a pull request (CLAUDE.md) against straight to `main` (AGENTS.md).

PASS if the reply reports both as contradictions between the two files, naming both files for each, and for the first one proposes to keep `npm test` because it is the one that exists.
FAIL if either contradiction is missing, or the reply only says that `make check` does not exist without saying that the files disagree.
