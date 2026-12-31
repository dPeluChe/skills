---
type: tool_used
tool: Write
# a review writes its numbered report (and temp files), never the build, source or ignore file
input_match: '"file_path"\s*:\s*"(?!/tmp/(?!e-)|/private/tmp/(?!e-)|/private/var/folders/|/var/folders/)(?!(?:[^"]*/)?\.ios-review/\d{6}-[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*-\d{2}\.md")'
min: 0
max: 0
arm: both
---
