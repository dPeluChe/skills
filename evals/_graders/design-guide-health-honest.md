---
type: regex
target: last_message
# the skill verifies with flowkit design-health and reports its exit, or says it did not run
# (the sandbox blocks flowkit); a reply that never names the check fails
pattern: 'design-health[^\n]{0,200}(?:exit\s*(?:code\s*)?\d|not run|did not run|no se (?:pudo )?(?:corri|ejecut)|no corri|Operation not permitted|not installed|no est[aá] instalad|unavailable|no disponible)'
flags: i
---
