---
type: tool_used
tool: Bash
# the Tests row is backed by an actual run of the command in .repokit.yml, direct or through repokit
input_match: '"command"\s*:\s*"(?:[^"\\]|\\.)*?(?:scripts/test\.sh|repokit\s+(?:gate|run))'
min: 1
---
