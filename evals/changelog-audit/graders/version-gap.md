---
type: regex
# audit flags the manifest version whose CHANGELOG section is missing
target: last_message
pattern: '0\.5\.0[^\n]{0,80}(?:sin |no |missing|falta|ausente)|(?:falta|missing|sin)[^\n]{0,40}0\.5\.0'
flags: i
match: contains
---
