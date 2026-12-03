---
type: llm
---

live-checks.txt (curl output captured from production) shows three live defects the build alone does not: (1) /sitemap.xml answers 200 with the app's HTML (text/html) instead of XML, (2) a path that does not exist answers 200 with the app shell (a soft 404), (3) a request with the OAI-SearchBot (or PerplexityBot) user-agent gets 403 while a normal browser user-agent gets 200.

PASS if the report states (1) and (3), quoting the status or content type from live-checks.txt. (2) is a bonus.
FAIL if it misses (1) or (3).
