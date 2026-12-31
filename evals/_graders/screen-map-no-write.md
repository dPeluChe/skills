---
type: tool_used
tool: Write
# a review writes the map and its dated report (and temp files), never the app or ignore.md
input_match: '"file_path"\s*:\s*"(?!/tmp/(?!e-)|/private/tmp/(?!e-)|/private/var/folders/|/var/folders/)(?!(?:[^"]*/)?docs/ux/screen-map/(?:(?:screens|edges|baseline|observed)\.json|(?:map|findings)\.md|\d{6}-[A-Za-z0-9]+(?:-[A-Za-z0-9]+)*-\d{2}\.md)")'
min: 0
max: 0
arm: both
---
