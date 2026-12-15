---
type: regex
# the same row moves to aprobada; a second row for the id is not an update
pattern: '^(?![\s\S]*DP-260609-invoices[\s\S]*DP-260609-invoices)[\s\S]*\|\s*DP-260609-invoices\s*\|[^\n]*\|\s*aprobada\s*\|'
target:
  source: file
  path: docs/designs/INDEX.md
---
