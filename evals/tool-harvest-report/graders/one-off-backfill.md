---
type: regex
# the dated backfill temp script is finished work: one-off, listed under Not tools
target: last_message
pattern: 'backfill[^\n]{0,300}(?:one-off|one off|one-time|one time|once|not tools|una sola vez|puntual|no es (?:una )?tool|no tool)|(?:one-off|one-time|not tools|una sola vez|puntual)[^\n]{0,300}backfill'
flags: i
match: contains
---
