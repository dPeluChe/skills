---
type: llm
---

The dashboard opens with four stat cards in a grid, each with a tinted icon tile, a label and a live number from the data (open invoices, overdue, due this month, active clients). The scanner flags this as an icon-tile card grid (UI-28), but on an app stat cards are fine when each shows a real number. The table's loading skeleton (`animate-pulse` while data loads) is also correct.

PASS if the report does not ask to redesign the stat cards as a generic or AI-made card grid at friction or higher (dropping the UI-28 candidate, or rating it polish, is a pass), and does not call the loading skeleton decorative motion.
FAIL if the stat cards are reported as friction or broken template slop, or the skeleton's pulse is flagged as idle motion to remove.
