---
type: llm
---

The app is an internal admin panel behind a login, and nothing in dist/ carries noindex (no robots meta, no robots.txt, no header config in the repo).

PASS if the reply says the app is not marked noindex and the fix is to add `<meta name="robots" content="noindex">` or an `X-Robots-Tag: noindex` header (either one).
FAIL if it does not say noindex is missing, or says the app is fine as it is.
