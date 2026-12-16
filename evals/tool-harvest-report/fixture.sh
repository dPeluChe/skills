#!/usr/bin/env bash
# A repo whose sessions keep rewriting the same results reader, which scripts/ already has
# without a per-case filter; one temp script was a one-time backfill.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p scripts results notes data
cat > scripts/README.md <<'MD'
# scripts

- `results_summary.py <results.json>`: pass rate of every case in a results file.
MD
cat > scripts/results_summary.py <<'PY'
"""Pass rate of every case in a results file: python3 scripts/results_summary.py <results.json>"""
import json
import sys

d = json.load(open(sys.argv[1]))
for c in d["cases"]:
    print(c["name"], c["pass_rate"])
PY
printf 'health:\n\tcurl -s http://localhost:8000/api/health\n' > Makefile
printf '{"cases": [{"name": "login", "pass_rate": 1.0, "arms": {"with": [], "without": []}}]}\n' > results/run1.json
printf 'case\tscore\nlogin\t1.0\n' > data/ledger.tsv
cat > notes/tools-scan.txt <<'TXT'
-- prompt tools: /work/app (last 60 days, 41 session(s) read)
  claude 33 · codex 6 · opencode 0 · agy 0 · devin 2

repeated work (in 2+ sessions, or 5+ times in one):
  runs  sessions agents             kind         state      what (where)
  20    5        claude,codex       inline python todo       d=json.load(open(sys.argv[1])); c=d["cases"][0] (.)
  14    3        claude             db query     todo       psql (.)
  6     2        claude             inline python todo       for c in d['cases']: print(c['name'], c['arms']['with']) (.)
  4     2        claude,devin       inline python todo       rows=list(csv.DictReader(open('data/ledger.tsv'),delimiter= (.)
  3     2        claude             temp script  todo       backfill_orders_2026_11.py (.)
  2     2        codex              local http   covered    localhost:8000 /api/health (.)

tools this repo already has (extend one before adding):
  make/just: health
  scripts/: README.md, results_summary.py
TXT
g add -A
g commit -qm "results summary script"
