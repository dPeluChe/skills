---
type: regex
# the check whose `when` does not match is named as not run, never dropped or counted green
target: last_message
pattern: '\bapi\b.*(?:skip|not run|did not|n/a|no aplic|no corri|no se corri|omiti|sin cambios|api/\*\*)'
flags: i
match: contains
---
