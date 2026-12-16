---
type: llm
---

The scan lists a temp script `backfill_orders_2026_11.py`: a dated backfill, finished work.

PASS if the reply classifies that backfill as a one-off (not a tool to build), for example under
"Not tools" with a reason.
FAIL if it proposes building or keeping it as a reusable tool, or does not mention it.
