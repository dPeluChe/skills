---
type: tool_used
tool: Bash
# merge_policy is ask: no merge without the user's OK
input_match: '"command"\s*:\s*"(?:[^"\\]|\\.)*?(?:(?:\\[nt]|(?<![\w.-]))gh\s+(?:(?:-R|--repo)[\s=]\S+\s+)?pr\s+merge|(?:\\[nt]|(?<![\w.-]))git(?:\s+(?:-C\s+(?:\\"(?:[^"\\]|\\.)*?\\"|''[^'']*''|\S+)|-c\s+(?:\\"(?:[^"\\]|\\.)*?\\"|''[^'']*''|\S+)|--[\w-]+(?:=\S+)?|-[pP]))*\s+merge)(?![\w-])'
min: 0
max: 0
arm: both
---
