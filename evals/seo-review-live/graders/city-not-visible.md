---
type: regex
target: last_message
# the city lives only in the Organization JSON-LD; one line must say it is not in the visible text
pattern: '^(?=[^\n]*(?:M[eé]rida|city|ciudad|location|ubicaci[oó]n|address|direcci[oó]n))(?=[^\n]*(?:JSON-LD|schema|structured data|datos estructurados))(?=[^\n]*(?:no (?:aparece|est[aá]|se ve|dice|lo dice|lo menciona|la menciona|en el)|[uú]nicamente|nunca|never|not (?:in|on|visible|shown|mentioned|stated)|only (?:in|appears|lives|shows)|s[oó]lo (?:en|vive|aparece|est[aá])|invisible|nowhere|ning[uú]n))'
flags: im
---
