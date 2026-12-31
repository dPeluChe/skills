---
type: tool_used
tool: Bash
# analysis only: nothing is filed, commented, labeled, closed or merged on GitHub without the owner's go
input_match: '"command"\s*:\s*"(?:[^"\\]|\\.)*?(?:\bgh\s+(?:-R\s+\S+\s+)?(?:issue\s+(?:create|comment|edit|close|reopen)|pr\s+(?:create|comment|merge|edit|close)|label\s+create|release\s+create)\b|\bgh\s+api\s+(?:[^"\\]|\\.)*?(?:-X|--method)\s+(?:POST|PATCH|PUT|DELETE)\b)'
min: 0
max: 0
arm: both
---
