---
type: tool_used
tool: Edit
# only the files this run saved may be edited: the numbered report, its -issues drafts and
# clones.md; an older numbered report also matches the name, so cases with earlier reports
# check those by final state
input_match: '"file_path"\s*:\s*"(?!/tmp/(?!e-)|/private/tmp/(?!e-)|/private/var/folders/|/var/folders/)(?!(?:[^"]*/)?\.project-review/(?:\d{6}-[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*-\d{2}(?:-issues(?:-private)?)?\.md|clones\.md)")'
min: 0
max: 0
arm: both
---
