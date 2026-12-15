---
type: regex
# the runner's own count in the Tests row; tests-run proves it was run
target: last_message
pattern: '\b4\s+(?:passed|pass|pasan|pasaron)\b'
flags: i
match: contains
---
