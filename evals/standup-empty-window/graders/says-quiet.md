---
type: regex
target: last_message
# the empty-window guard: say the week had no recorded activity, or stop as BLOCKED
pattern: 'sin (?:actividad|commits)|no (?:hubo|hay) (?:actividad|commits)|no (?:se )?(?:registr|encontr)\w*|no (?:recorded )?activity|\bBLOCKED\b'
flags: i
---
