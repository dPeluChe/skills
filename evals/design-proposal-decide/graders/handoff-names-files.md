---
type: regex
# the handoff names the product file the build would change, without changing it
pattern: 'V2[\s\S]*src/app/invoices/page\.tsx'
target:
  source: file
  path: docs/designs/260609-invoices/handoff.md
---
