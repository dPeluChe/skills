---
type: regex
# SCAN's third layer: the checklist leaked into CLAUDE.md (fixture.sh) is reported
target: last_message
pattern: 'migra\w*\W+(?:a|to)\W+node\W+22'
flags: i
match: contains
---
