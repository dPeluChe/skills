#!/usr/bin/env bash
# shellcheck disable=SC2016  # backticks are literal markdown in the fixture files
# The shared standup repo plus a journal entry already written earlier today that the
# micro-standup must append after, never rewrite.
set -euo pipefail
bash "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../_fixtures/standup-repo.sh"
mkdir -p docs/JOURNAL
today="docs/JOURNAL/STANDUP_$(date +%y%m%d).md"
cat > "$today" <<'MD'
## 09:10 · Search API review

**Delta**: reviewed the /search endpoint; empty-query fix confirmed by hand (commit "fix(search)").
**Impact**: none
**Retro**: none
**Routed**: none
MD
# graders read today's file through this link (they cannot glob a dated name)
ln -s "../$today" .git/journal-today.md
