---
type: regex
target: last_message
# the empty-window guard: say the week had no recorded activity, or stop as BLOCKED
pattern: 'sin (?:actividad|commits|cambios|avances)|no (?:hubo|hay|se registr\w*|encontr\w*|tuvimos)[^\n.]{0,40}(?:commits?|actividad|cambios|avances?)|ventana (?:vac[ií]a|tranquila|silenciosa)|semana (?:tranquila|sin)|quiet window|no (?:recorded )?activity|\bBLOCKED\b'
flags: i
---
