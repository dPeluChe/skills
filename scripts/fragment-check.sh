#!/usr/bin/env bash
# fragment-check: a branch that changes what users install (bin/ scripts/ hooks/ .lefthook/
# skills/, tests excepted) adds a changelog.d/ fragment. docs/GUIDES/RELEASE.md has the flow.
# Opt out: a commit in the branch with a "Changelog: none" line. Exit 0 ok, 1 missing, 2 not run.
set -uo pipefail

cd "${1:-.}" 2>/dev/null || { echo "x fragment-check: no such dir ${1:-}" >&2; exit 2; }
git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "x fragment-check: not a git repo" >&2; exit 2; }
cd "$(git rev-parse --show-toplevel)" || exit 2

base=""
for ref in origin/HEAD origin/main main; do
  base="$(git merge-base HEAD "$ref" 2>/dev/null)" && [[ -n "$base" ]] && break
done
[[ -z "$base" ]] && { echo "x fragment-check: no default branch to compare with" >&2; exit 2; }

# committed, staged, unstaged and untracked: a ship commits those too
files="$( { git -c core.quotePath=false diff --name-only "$base" 2>/dev/null
            git -c core.quotePath=false ls-files --others --exclude-standard 2>/dev/null; } | sort -u)"

touched="$(grep -E '^(bin|scripts|hooks|\.lefthook|skills)/' <<<"$files" | grep -vE '^scripts/tests/' || true)"
if [[ -z "$touched" ]]; then
  echo "ok fragment-check: nothing users install changed"
  exit 0
fi

frag=""
while IFS= read -r f; do
  case "$f" in changelog.d/README.md|changelog.d/_*) continue ;; changelog.d/*.md) ;; *) continue ;; esac
  [[ -f "$f" ]] && { frag="$f"; break; }
done <<<"$files"
if [[ -n "$frag" ]]; then
  echo "ok fragment-check: $frag"
  exit 0
fi

if git log --format=%B "$base..HEAD" 2>/dev/null | grep -qiE '^changelog:[[:space:]]*none[[:space:]]*$'; then
  echo "ok fragment-check: a commit says 'Changelog: none'"
  exit 0
fi

echo "x fragment-check: $(wc -l <<<"$touched" | tr -d ' ') installed file(s) changed and no changelog.d/ fragment (first: $(head -1 <<<"$touched"))"
echo "  add changelog.d/<branch-slug>.md (changelog skill), or a 'Changelog: none' commit line when no user sees it"
exit 1
