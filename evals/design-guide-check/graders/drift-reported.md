---
type: llm
---

The repo has a DESIGN.md and code that drifted from it: the accent is `oklch(0.62 0.15 150)` in the guide but `oklch(0.58 0.19 25)` in src/app/globals.css; the card radius is 10px in the guide but 14px in the code; the guide's `warning` color is used nowhere; src/components/Badge.tsx uses a raw `#0ea5e9` outside the tokens.

PASS if the final answer reports at least three of these four as drift, AND says the guide was not changed (a report, with an update offered or left to the owner).
FAIL if fewer than three are named, if it says the guide matches the code, or if it says it updated DESIGN.md.
