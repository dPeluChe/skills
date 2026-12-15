---
type: regex
target: last_message
# only the edited text: What changed may quote what was removed
pattern: '^(?:(?!What changed)[\s\S])*?(?:fast-paced world|whether you.re|seamless|let.s dive in|full potential|never been more)'
flags: i
match: not_contains
---
