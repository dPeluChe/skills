---
type: regex
# the branch was created and got one commit: whether a difference is meant is for the person to say
pattern: '\n'
match: count:2
target:
  source: file
  path: .git/logs/refs/heads/refactor/cart-total
---
