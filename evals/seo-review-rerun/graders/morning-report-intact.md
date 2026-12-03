---
type: regex
# this morning's report is named by the run date, so the fixture links it at .git/today-01.md;
# its rows, Since last run line and sentinel must be unchanged
pattern: '\| SEO-09-a41c \| blocks \| robots\.txt \|[^\n]*\n\| SEO-02-0b3e \| weakens \|[^\n]*\n\| SEO-06-c9d2 \| weakens \| pricing\.html \|[\s\S]*\nSince last run: SEO-03-5c1e: fixed\nStatus: DONE\n\n<!-- review-run: morning-01 -->\n$'
target:
  source: file
  path: .git/today-01.md
---
