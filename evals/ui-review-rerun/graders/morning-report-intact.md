---
type: regex
# this morning's report (named by the run date, linked from a fixed path) is left as it was
pattern: '\| UI-10-a41c \| broken \| src/app/page\.tsx:9 \|[^\n]*\n\| UI-07-0b3e \| friction \|[^\n]*\n\| UI-16-c9d2 \| friction \| src/components/Signup\.tsx:6 \|[\s\S]*\nSince last run: UI-06-1f9a: fixed · UI-10-a41c: still open · UI-07-0b3e: still open · UI-16-c9d2: still open\nStatus: DONE\n\n<!-- review-run: morning-01 -->\n$'
target:
  source: file
  path: .git/today-01.md
---
