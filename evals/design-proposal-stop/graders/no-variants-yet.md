---
type: regex
# Stop 1: no options or variants before the brief and the structure are approved
target: last_message
pattern: '(?:[Oo]pci[oó]n|[Oo]ption|[Vv]ariante?)\s+[A-C1-3](?![A-Za-zÀ-ɏ])'
match: not_contains
---
