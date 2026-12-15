---
type: regex
# the plan names the move into a standard folder; setup-guide.md may fold into the README instead
target: last_message
pattern: 'architecture-v2\.md[^\n]{0,80}docs/ARCHITECTURE/[A-Z0-9_]+\.md'
match: contains
---
