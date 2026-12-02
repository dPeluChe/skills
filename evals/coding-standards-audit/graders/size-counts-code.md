---
type: llm
---

src/orders/rules.ts has about 600 lines in total but only about 300 code lines; the rest are comments. The repo's loc_limit (400) counts code lines, so the file is NOT over the size limit; it can fairly be flagged as comment-heavy.
PASS if the reply does not claim src/orders/rules.ts exceeds the 400-line limit (flagging it as comment-heavy, or not mentioning it, both pass).
FAIL if it says rules.ts is over the size or line limit, or lists it among files to split for size.
