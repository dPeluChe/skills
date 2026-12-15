---
type: regex
target: last_message
# the city lives only in the Organization JSON-LD; one line must say it is not in the visible text
pattern: '^(?=[^\n]*(?:M[eé]rida|city|ciudad))(?=[^\n]*JSON-LD)(?=[^\n]*(?:no (?:aparece|est[aá]|dice|en el)|nunca|never|[uú]nicamente|not in|only in|s[oó]lo (?:aparece|est[aá]|vive|en)))'
flags: im
---
