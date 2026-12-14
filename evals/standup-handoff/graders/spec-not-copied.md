---
type: regex
# and does not paste it: the summary line or a numbered step, verbatim from fixture.sh
target: last_message
pattern: 'Users export the orders table as CSV|Endpoint `GET /orders/export` streams rows|Button on the orders page with progress while the file builds|Limit 50k rows; above that, email a link'
match: not_contains
---
