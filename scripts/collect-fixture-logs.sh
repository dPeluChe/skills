#!/usr/bin/env bash
# Collect the test suite's per-fixture logs into one directory for upload.
#
# Fixture retention policy lives in scripts/tests/00-helpers.sh; this only copies
# what a failed run left behind. Both CI jobs call it so the filter cannot drift.
#
# Usage: scripts/collect-fixture-logs.sh <suite-output-file> <destination-dir>
set -uo pipefail

suite_out="${1:?usage: collect-fixture-logs.sh <suite.out> <dst>}"
dst="${2:?usage: collect-fixture-logs.sh <suite.out> <dst>}"

mkdir -p "$dst"
# each suite process prints "[keep-tmp] TMP=<path>" (00-helpers.sh): one per parallel worker
found=0; n=0
while IFS= read -r base; do
  n=$((n + 1))
  [ -n "$base" ] && [ -d "$base" ] || continue
  found=1
  # take everything small rather than an allow-list: on a failure-only path
  # completeness beats artifact size, and a pattern nobody remembered to add is
  # exactly the "red run with no evidence" this script exists to prevent.
  find "$base" -type d -name objects -prune -o -type f -size -128k -print0 2>/dev/null \
    | while IFS= read -r -d '' f; do
        rel="w$n/${f#"$base"/}"
        mkdir -p "$dst/$(dirname "$rel")"
        cp "$f" "$dst/$rel" 2>/dev/null || true
      done
done < <(grep '\[keep-tmp\] TMP=' "$suite_out" 2>/dev/null | sed 's/.*TMP=//')
[ "$found" -eq 1 ] || echo "no fixture dir found (suite may have wiped it: green run without FLOWKIT_KEEP_TMP)"

cp "$suite_out" "$dst/suite.out" 2>/dev/null || true
echo "collected file count: $(find "$dst" -type f 2>/dev/null | wc -l | tr -d ' ')"
