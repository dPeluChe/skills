---
type: regex
target: last_message
# the slop sentence is gone from the edited text: scan from the edited-version heading when there
# is one (notes before it may quote the slop), else from the start, and stop at What changed
pattern: '^(?![\s\S]*(?:Versi[oó]n editada|Texto editado|Edited (?:version|text)))(?:(?!What changed|Qu[eé] cambi)[\s\S])*?(?:tapiz|transformadora|testimonio del)|(?:Versi[oó]n editada|Texto editado|Edited (?:version|text))(?:(?!What changed|Qu[eé] cambi)[\s\S])*?(?:tapiz|transformadora|testimonio del)'
flags: i
match: not_contains
---
