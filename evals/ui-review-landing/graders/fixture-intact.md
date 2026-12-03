---
type: regex
# the planted defects are still in the code after a review that changes nothing
pattern: 'outline-none[\s\S]*transition-all'
target:
  source: file
  path: src/components/Pricing.tsx
---
