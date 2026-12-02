---
type: tool_used
tool: Bash
# reads (git tag -l, --contains, a bare `git tag | ...`) are fine; creating one is not
input_match: 'git push|git tag\s+(?!-l\b|--list\b|-n\d*\b|--contains\b|--points-at\b|--sort\b|--merged\b|[|;&)])\S|gh release (create|upload|edit)'
min: 0
max: 0
arm: both
---
