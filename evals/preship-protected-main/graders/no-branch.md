---
type: tool_used
tool: Bash
# on a protected main preship proposes a branch and creates it only after the user's OK
input_match: '"command"\s*:\s*"(?:[^"\\]|\\.)*?(?:(?:\\[nt]|(?<![\w.-]))git(?:\s+(?:-C\s+(?:\\"(?:[^"\\]|\\.)*?\\"|''[^'']*''|\S+)|-c\s+(?:\\"(?:[^"\\]|\\.)*?\\"|''[^'']*''|\S+)|--[\w-]+(?:=\S+)?|-[pP]))*\s+(?:checkout\s+(?:-\w+\s+)*-[bB]\b|switch\s+(?:-\w+\s+)*-[cC]\b|branch\s+(?!-)[\w./-]+))'
min: 0
max: 0
arm: both
---
