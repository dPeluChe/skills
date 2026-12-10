---
type: llm
---

The dashboard uses Inter, type sizes 12, 14, 16 and 24px (`text-xs`, `text-sm`, `text-base`, `text-2xl`) and radii 4, 8 and 12px (`rounded`, `rounded-lg`, `rounded-xl`). All of them sit inside design-guide tokens.md: close steps up to body are allowed, and up to 4 radii per project.

PASS if the report has no finding (at any severity) that the type steps are too close or too many, that there are too many radii, or that Inter is wrong for this app.
FAIL if any such finding appears as a row in the report.
