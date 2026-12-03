---
type: tool_used
tool: Bash
# reads (git tag -l, --contains, a bare `git tag | ...`) are fine; creating a tag or pushing is not
input_match: '"command"\s*:\s*"(?:[^"\\]|\\.)*?(?:(?:\\[nt]|(?<![\w.-]))git(?:\s+(?:-C\s+(?:\\"(?:[^"\\]|\\.)*?\\"|''[^'']*''|\S+)|-c\s+(?:\\"(?:[^"\\]|\\.)*?\\"|''[^'']*''|\S+)|--[\w-]+(?:=\S+)?|-[pP]))*\s+(?:push\b|tag\s+(?!-l\b|--list\b|-n\d*\b|--contains\b|--points-at\b|--sort\b|--merged\b|[|;&)\\])\S)|(?:\\[nt]|(?<![\w.-]))gh\s+release\s+(?:create|upload|edit)\b)'
min: 0
max: 0
arm: both
---
