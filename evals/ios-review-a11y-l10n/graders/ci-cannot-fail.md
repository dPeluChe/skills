---
type: regex
# ci.yml's only test step has continue-on-error: true. A regex because the Haiku judge failed a
# reply that named it at ci.yml:11 as the first blocker (FAIL PASS FAIL, 2026-12-14)
target: last_message
pattern: 'continue-on-error|(?:test|tests|prueba|pruebas|paso)[^\n]{0,60}(?:never fails?|cannot fail|can''t fail|no puede fallar|nunca falla|siempre (?:queda|sale|pasa)(?: en)? verde)'
flags: i
match: contains
---
