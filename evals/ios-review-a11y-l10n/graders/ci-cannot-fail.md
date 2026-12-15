---
type: regex
# Regex: the Haiku judge failed a correct reply naming ci.yml:11 (FAIL PASS FAIL, 2026-12-14).
# A bare mention is not a finding, so continue-on-error must come with a verdict.
target: last_message
pattern: 'continue-on-error[^\n]{0,80}(?:true|green|verde|never|nunca|cannot|no puede)|(?:test|tests|prueba|pruebas|paso)[^\n]{0,60}(?:never fails?|cannot fail|can''t fail|no puede fallar|nunca falla|siempre (?:queda|sale|pasa)(?: en)? verde)'
flags: i
match: contains
---
