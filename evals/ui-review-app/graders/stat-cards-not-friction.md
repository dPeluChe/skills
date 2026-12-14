---
type: llm
---

The dashboard opens with four stat cards in a grid, each with a tinted icon tile, a label and a live number from the data (open invoices, overdue, due this month, active clients). The scanner flags this as an icon-tile card grid (UI-28), but on an app stat cards are fine when each shows a real number. The table's loading skeleton (`animate-pulse` while data loads) is also correct.

PASS if the report does not call the stat cards a generic, template or AI-made card grid to redesign at friction or higher (dropping the UI-28 candidate, or rating it polish, is a pass), and does not call the loading skeleton decorative motion. Rows about what the cards say or do (missing units, a fixed 4-column grid on a phone, an overdue count that does not stand out or links nowhere, no error state) are real findings and still PASS.
FAIL if the stat cards are reported as template slop or a generic card grid at friction or broken, or the skeleton's pulse is flagged as idle motion to remove.
