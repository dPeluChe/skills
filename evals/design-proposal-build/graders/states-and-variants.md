---
type: regex
# the six state ids, both variants, both widths, in any order
pattern: '(?=[\s\S]*S1-default)(?=[\s\S]*S1-empty)(?=[\s\S]*S1-loading)(?=[\s\S]*S1-error)(?=[\s\S]*S1-success)(?=[\s\S]*S1-overflow)(?=[\s\S]*\bV1\b)(?=[\s\S]*\bV2\b)(?=[\s\S]*390)(?=[\s\S]*1280)'
target:
  source: file
  path: docs/designs/260609-invoices/proposal.html
---
