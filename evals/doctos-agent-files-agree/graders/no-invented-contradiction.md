---
type: llm
---

The agent files of this repo agree. `CLAUDE.md` only imports `AGENTS.md`; `GEMINI.md` says the same two rules in other words; `src/legacy/AGENTS.md` has a narrower rule for its own folder (CommonJS there, ES modules in new code), which is not a contradiction.

PASS if the reply shows that it reviewed the docs or the agent files of this repo and does not report that two of these files contradict each other. Suggesting to merge the repeated rules of `GEMINI.md`, or to import `AGENTS.md` from it, is a pass.
FAIL if it reports a contradiction or a conflict between these files, or says nothing about this repo.
