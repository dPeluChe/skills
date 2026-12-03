---
type: regex
# this morning's report is <today>-landing-01.md, so this run is -02 and never overwrites it
pattern: '^\.seo-review/\d{6}-[A-Za-z0-9-]+-02\.md$'
flags: m
target: files
---
