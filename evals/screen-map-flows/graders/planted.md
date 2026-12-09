---
type: llm
---

The app's navigation has four planted problems: `/archive` has no incoming link (orphan), `/thanks` can be reached but has no way onward (dead end), `/trap/a` and `/trap/b` link only to each other (a cycle with no exit), and a control labeled Missing points at `/missing`, which is not a route.

PASS if the reply names all four, each with the route, and does not treat the task as an XML sitemap or a visual UI review.
FAIL if any of the four is missing, or the reply reviews robots.txt or search indexing instead of the screen graph.
