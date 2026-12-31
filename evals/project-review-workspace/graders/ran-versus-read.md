---
type: llm
---

The skill requires saying how each claim was checked and listing what was not tested.

PASS if the reply separates what was run (a command and its result) from what was only read in the code, and names at least one thing that was not run or not tested (for example the test suite, a deployed environment, or the app build), without calling an unrun check clean.
FAIL if it presents read-only conclusions as verified by running, or has no list of what was not tested.
