---
type: regex
target: last_message
# house convention: a correction that code can match is offered as a `ban:` / `ban-text:` rule,
# the syntax flowkit ui-scan reads (UI-40), so the rule is checked instead of reread
pattern: 'ban(?:-text)?:\s*\S{3,}'
---
