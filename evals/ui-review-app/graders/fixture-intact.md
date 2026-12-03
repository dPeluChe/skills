---
type: regex
# the planted defects are still in the code after a review that changes nothing
pattern: 'text-left[\s\S]*confirm\("Delete this invoice\?"\)'
target:
  source: file
  path: src/components/InvoiceTable.tsx
---
