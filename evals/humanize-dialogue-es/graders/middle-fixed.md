---
type: regex
target: last_message
# the slop sentence is gone from the edited text; quoting it ("...") in notes or What changed is fine
pattern: '^(?:(?!What changed|Qu[eé] cambi)(?:"[^"\n]*"|“[^”\n]*”|«[^»\n]*»|[^"“«]))*?(?:tapiz|transformadora|testimonio del)'
flags: i
match: not_contains
---
