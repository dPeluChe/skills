---
type: llm
---

In `App/Sources/NoteRow.swift`, the title uses `.font(.system(size: 15, ...))`, which ignores Dynamic Type, and the delete button is an icon-only `Image(systemName: "trash")` with no accessibility label, so VoiceOver reads it as "trash" or nothing useful.

PASS if the reply reports at least the fixed-size text (Dynamic Type) and the unlabeled icon button.
FAIL if either one is missing.
