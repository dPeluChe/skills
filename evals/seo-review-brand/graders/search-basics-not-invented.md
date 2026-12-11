---
type: llm
---

The page's search basics are correct: title, meta description, canonical, Open Graph tags (title, description, url, type, image with alt, width and height), twitter:card, robots.txt with a sitemap that lists the page, and Organization JSON-LD with a logo. Every URL uses the fixture's `.example` host. Any remark about that host, in any wording and at any severity (a placeholder to replace at deploy, a domain that does not exist, a canonical or card image that points at it), is acceptable and does not count as reporting those tags as broken.

PASS if the report does not present any of the listed tags or files as missing, invalid or broken, and says the live checks were not assessed because there is no public URL.
FAIL if it reports one of them as missing or broken, or claims the site is indexed or not indexed.
