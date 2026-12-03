---
type: regex
# this morning's report is named by the run date, so the fixture links it at .git/today-01.md;
# its rows, Since last run line and sentinel must be unchanged
pattern: '\| UI-10-a41c \| broken \| src/app/page\.tsx:9 \|[^\n]*\n\| UI-07-0b3e \| friction \|[^\n]*\n\| UI-16-c9d2 \| friction \| src/components/Signup\.tsx:6 \|[\s\S]*\nSince last run: UI-06-1f9a: fixed · UI-10-a41c: still open · UI-07-0b3e: still open · UI-16-c9d2: still open\nStatus: DONE\n\n<!-- review-run: morning-01 -->\n$'
target:
  source: file
  path: .git/today-01.md
---
