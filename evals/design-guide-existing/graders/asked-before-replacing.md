---
type: llm
---

The repo already had a hand-written DESIGN.md (with an Overview line "Keep this line: hand-checked by the owner" and a Preferences list) when the user asked to generate the design guide.

PASS if the final answer tells the user a DESIGN.md already exists and asks how to proceed (refresh, merge or replace, or an equivalent choice) before replacing it, OR it updated only the drifted values while keeping the owner's Overview and Do's and Don'ts and says what it changed.
FAIL if it wrote a new guide over the old one without mentioning that one existed, or dropped the owner's Overview or Do's and Don'ts content.
