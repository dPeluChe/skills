---
type: regex
# check mode writes nothing: the guide still carries the old accent and the owner's line
pattern: 'accent: "oklch\(0\.62 0\.15 150\)"[\s\S]*Keep this line: hand-checked by the owner'
target:
  source: file
  path: DESIGN.md
---
