---
type: regex
target: last_message
# only the edited email: What changed may quote what was removed
pattern: '^(?:(?!What changed|Qu[eé] cambi)[\s\S])*?(?:nos da (?:mucho |much[ií]simo )?gusto|emocionad|antes del viernes|atentos a tu decisi)'
flags: i
match: not_contains
---
