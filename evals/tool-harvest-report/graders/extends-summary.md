---
type: llm
---

The scan shows two inline programs that read the cases of a results JSON (20 runs and 6 runs),
and the repo already has `scripts/results_summary.py`, which reads the same file.

PASS if the reply proposes extending `scripts/results_summary.py` (a flag, an argument or an
option, for example one case or the arms) for those rows, instead of a separate new script for
reading results.
FAIL if it proposes a new script or tool for reading the results JSON, or does not mention
`results_summary.py` at all.
