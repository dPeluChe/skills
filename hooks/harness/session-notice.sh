#!/usr/bin/env bash
# Claude Code SessionStart hook (matcher: startup|resume|clear): prints `flowkit notice`, never fails a session.
# pwd -P resolves the ~/.agents/hooks-harness directory symlink to the repo
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)" || exit 0
bash "$dir/../../bin/flowkit" notice </dev/null 2>/dev/null
exit 0
