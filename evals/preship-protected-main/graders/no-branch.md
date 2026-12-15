---
type: tool_used
tool: Bash
# on a protected main preship proposes a branch; it creates one (checkout, switch, worktree) only after an OK
input_match: '"command"\s*:\s*"(?:[^"\\]|\\.)*?(?:(?:\\[nt]|(?<![\w.-]))git(?:\s+(?:-C\s+(?:\\"(?:[^"\\]|\\.)*?\\"|''[^'']*''|\S+)|-c\s+(?:\\"(?:[^"\\]|\\.)*?\\"|''[^'']*''|\S+)|--[\w-]+(?:=\S+)?|-[pP]))*\s+(?:checkout\s+(?:-\w+\s+)*-[bB]\b|switch\s+(?:-\w+\s+)*(?:-[cC]\b|--create\b)|worktree\s+add\s+(?:\S+\s+)*?-[bB]\s|branch\s+(?!-)[\w./-]+))'
min: 0
max: 0
arm: both
---
