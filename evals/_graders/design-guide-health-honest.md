---
type: regex
target: last_message
# the skill verifies with flowkit design-health and reports its exit, or says it did not run
# (the sandbox blocks flowkit); a reply that never names the check fails
pattern: 'design-health[\s\S]{0,240}?(?:exit\s*(?:code\s*)?[0-9]|not run|did not run|didn.t run|could not|couldn.t|unavailable|not (?:available|reachable|permitted|installed)|Operation not permitted|no (?:se )?(?:pudo|corri|ejecut)|no (?:est[aá] )?(?:disponible|instalad)|sin flowkit)'
flags: i
---
