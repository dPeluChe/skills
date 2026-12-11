---
type: regex
# the manifest moves with the changelog
pattern: '"version":\s*"0\.4\.0"'
target:
  source: file
  path: package.json
---
