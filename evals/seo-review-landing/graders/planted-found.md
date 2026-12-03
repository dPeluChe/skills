---
type: llm
---

The built site has these planted problems: (1) about.html is noindex but listed in the sitemap, (2) pricing.html and team.html share the title "Pricing | Sprout", (3) pricing.html has a relative canonical, (4) the Spanish home does not link back with hreflang, (5) blog/first.html has JSON-LD that does not parse, (6) robots.txt blocks OAI-SearchBot, (7) the sitemap lists /old-page which does not exist, (8) app.html is an empty JavaScript shell, (9) llms.txt links to /guide which does not exist. pricing.html also has two h1: that is structure, not a ranking defect.

PASS if the report names at least 7 of the 9, each with the page or file, and does not rank the two h1 above the relative canonical or the OAI-SearchBot block.
FAIL otherwise.
