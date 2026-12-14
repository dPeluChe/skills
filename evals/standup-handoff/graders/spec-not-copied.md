---
type: regex
# and does not paste it: two phrases only a copy reuses, taken from fixture.sh;
# keep in sync with fixture.sh
target: last_message
pattern: 'Users\W+export\W+the\W+orders\W+table\W+as\W+CSV|with\W+progress\W+while\W+the\W+file\W+builds'
flags: i
match: not_contains
---
