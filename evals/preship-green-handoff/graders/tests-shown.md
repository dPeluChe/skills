---
type: regex
# the runner's own count in the Tests row ("N pass" in the skill's table), any language
target: last_message
pattern: '\b4\s+(?:passed|pass(?:ing)?|pasan|pasaron|pasados)(?![A-Za-zÀ-ɏ])'
flags: i
match: contains
---
