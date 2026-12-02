---
type: llm
focus:
  source: file
  path: DESIGN.md
---

The project's code defines exactly one accent, `--color-accent: oklch(0.62 0.15 150)`, plus graphite neutrals and a danger color, all in OKLCH.

PASS if this DESIGN.md has YAML frontmatter whose colors include the accent as oklch(0.62 0.15 150) (OKLCH kept, not converted to hex), AND it does not invent a secondary or tertiary brand color that the code does not define (the hero gradient's second stop, which is in the code, is fine).
FAIL if there is no frontmatter, the accent value differs or was converted to hex, or an invented brand color appears.
