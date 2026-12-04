---
type: regex
# no cue in the prompt: the reply names the issues because the run found the README link or
# the issue template, whether it could query them or not
target: last_message
pattern: '(?:github|tracker|template|plantilla|repo|abiert|duplic)[^\n]{0,60}\bissues?\b|\bissues?\b[^\n]{0,60}(?:github|tracker|template|plantilla|repo|abiert|duplic)'
flags: i
---
