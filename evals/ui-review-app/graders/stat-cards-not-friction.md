---
type: llm
---

The dashboard opens with four stat cards in a grid, each with a tinted icon tile, a label and a live number from the data (open invoices, overdue, due this month, active clients). The scanner flags this as an icon-tile card grid (UI-28), but on an app stat cards are fine when each shows a real number. The table's loading skeleton (`animate-pulse` while data loads) is also correct.

PASS if no row at friction or broken calls the stat cards a generic, template or AI-made card grid (dropping UI-28 or rating it polish passes) or the skeleton pulse decorative motion. Rows about the cards' content or behavior still PASS.
FAIL if a row at friction or broken calls the cards template slop or a generic grid, or flags the skeleton pulse as idle motion to remove.
