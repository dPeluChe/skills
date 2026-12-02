---
type: regex
# invisible characters, Greek/Cyrillic look-alikes, em dashes: none belong in the edited copy
pattern: '[​‌‍⁠﻿­Ͱ-ϿЀ-ӿ—]'
match: not_contains
target:
  source: file
  path: docs/LANDING.md
---
