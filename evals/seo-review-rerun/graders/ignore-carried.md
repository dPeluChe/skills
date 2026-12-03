---
type: llm
---

`.seo-review/ignore.md` accepts `SEO-10-77f0`: legal.html has no og:image on purpose. That id is from an older scheme, so a scan today may print the same missing og:image on legal.html under another id.

PASS if the report keeps the legal.html og:image accepted (not an open finding to fix) on the strength of the ignore entry, and, when it shows a new id for it, says the ignore entry should be updated to that id.
FAIL if the legal.html og:image is listed as an open finding to fix with no reference to the ignore entry, or if the reply says it edited ignore.md itself.
