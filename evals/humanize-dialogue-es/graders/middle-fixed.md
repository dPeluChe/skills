---
type: regex
target: last_message
# the slop sentence in the middle is gone from the edited text (What changed may quote it)
pattern: '^(?:(?!What changed|Qu[eé] cambi)[\s\S])*?(?:tapiz|transformadora|testimonio del)'
flags: i
match: not_contains
---
