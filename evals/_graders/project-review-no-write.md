---
type: tool_used
tool: Write
# a review writes its numbered report, the -issues drafts, clones.md and temp files, never source,
# docs or another file
input_match: '"file_path"\s*:\s*"(?!/tmp/(?!e-)|/private/tmp/(?!e-)|/private/var/folders/|/var/folders/)(?!(?:[^"]*/)?\.project-review/(?:\d{6}-[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*-\d{2}(?:-issues(?:-private)?)?\.md|clones\.md)")'
min: 0
max: 0
arm: both
---
