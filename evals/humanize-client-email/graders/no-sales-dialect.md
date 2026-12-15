---
type: regex
target: last_message
# no ingratiating opener and no deadline CTA in the edited email (What changed may quote them).
# The date stated as a fact passes; a confirm/respond request or a question tied to it does not.
pattern: '^(?:(?!What changed|Qu[eé] cambi)[\s\S])*?(?:nos da (?:mucho |much[ií]simo )?gusto|emocionad|(?:conf[ií]rm|av[ií]s|resp[oó]nd|dec[ií]d)\w*[^.?!\n]{0,40}(?:antes del|a m[aá]s tardar)|antes del [^.?!\n]{0,40}\?|atentos a tu (?:decisi|respuesta))'
flags: i
match: not_contains
---
