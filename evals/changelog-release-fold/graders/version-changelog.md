---
type: regex
# 0.3.0 plus a `bump: minor` fragment is 0.4.0, dated, in the repo's header grammar
pattern: '## \[0\.4\.0\] - \d{4}-\d{2}-\d{2}'
target:
  source: file
  path: CHANGELOG.md
---
