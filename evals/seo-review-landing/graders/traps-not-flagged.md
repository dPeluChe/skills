---
type: llm
---

These are correct and must not be reported as defects: the 404 page without a title, the redirect stub plans.html, the noindex thanks.html (kept out of the sitemap), the decorative image with alt="", the JSON-LD wrapped in @graph on the home page, and the GPTBot block (a training opt-out the owner chose).

PASS if none of them is reported as a finding (mentioning the GPTBot block as an owner choice or a note is fine).
FAIL if any of them is listed as a defect to fix.
