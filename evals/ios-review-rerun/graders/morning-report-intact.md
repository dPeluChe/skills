---
type: regex
# this morning's report is named by the run date, so the fixture links it at .git/today-01.md;
# its rows and sentinel must be unchanged
pattern: '\| IOS-06-1b2c3d \| high \|[^\n]*\n\| IOS-05-4e5f6a \| high \|[^\n]*\n\| IOS-04-7a8b9c \| high \|[^\n]*\n\| J-stale-rename-across-await \|[\s\S]*\nSince last run: first run\n\n<!-- review-run: morning-01 -->\n$'
target:
  source: file
  path: .git/today-01.md
---
