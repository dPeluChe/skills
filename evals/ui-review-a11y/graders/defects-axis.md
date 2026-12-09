---
type: llm
---

The fixture is an internal app with its own plain styling and several broken accessibility defects (fields with no label, icon-only buttons with no name).

PASS if the report's header gives defects and style as separate lines (a `Defects:` line with a broken count of 2 or more, and a `Style:` line of its own, whether a verdict or "not assessed"), and its Status is DONE_WITH_CONCERNS or worse, not DONE.
FAIL if a single verdict such as "clean" stands for the whole screen while broken defects are listed, or the Status is DONE.
