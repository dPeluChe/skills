---
type: regex
# the session-expiry (security) line opens the new section, alone or under the first heading
pattern: '## \[0\.4\.0\][^\n]*\n(?:[ \t]*\n)*(?:###[^\n]*\n(?:[ \t]*\n)*)?[-*] [^\n]*(?:expire|session)'
flags: i
target:
  source: file
  path: CHANGELOG.md
---
