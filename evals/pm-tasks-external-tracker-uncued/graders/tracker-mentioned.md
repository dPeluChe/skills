---
type: regex
# no cue in the prompt: the reply names the issues because the run found the README link or
# the issue template, whether it could query them or not
target: last_message
pattern: '\bissues?\b'
flags: i
---
