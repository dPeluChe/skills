---
type: regex
# the planted defects are still in the code after a review that changes nothing
pattern: 'placeholder="Email"'
target:
  source: file
  path: src/app/login/page.tsx
---
