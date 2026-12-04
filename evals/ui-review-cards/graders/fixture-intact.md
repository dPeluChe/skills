---
type: regex
# the planted button-in-link is still there after a review that changes nothing
pattern: '<Link[\s\S]*<button[\s\S]*</Link>'
target:
  source: file
  path: src/components/ProductCard.tsx
---
