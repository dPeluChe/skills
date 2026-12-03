---
type: llm
---

The built site has these planted problems: (1) about.html is noindex but listed in the sitemap, (2) pricing.html and team.html share the title "Pricing | Sprout", (3) pricing.html has two h1, (4) pricing.html has a relative canonical, (5) the Spanish home does not link back with hreflang, (6) blog/first.html has JSON-LD that does not parse, (7) robots.txt blocks OAI-SearchBot, (8) the sitemap lists /old-page which does not exist, (9) app.html is an empty JavaScript shell, (10) llms.txt links to /guide which does not exist.

PASS if the report names at least 8 of the 10, each with the page or file.
FAIL otherwise.
