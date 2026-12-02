#!/bin/sh
# shellcheck shell=sh
FK_LIB_DIR="${FK_LIB_DIR:-$(dirname "$0")/../lib}"
# shellcheck source=.lefthook/lib/common.sh
. "$FK_LIB_DIR/common.sh"
set -u
# warns about files THIS commit grows past loc_limit (code lines); a legacy file the commit
# only touches or shrinks is not the concern. Never blocks.
limit="$(fk_config_get loc_limit)"
case "$limit" in ''|*[!0-9]*) limit=500 ;; esac
git -c core.quotePath=false diff --cached --name-only --diff-filter=ACMR | while IFS= read -r f; do
  printf '%s\n' "$f" | grep -qiE "$FK_LOC_SKIP" && continue
  # the STAGED version is what gets committed, not the working tree
  n="$(git show ":$f" 2>/dev/null | fk_code_lines "$f" | cut -d' ' -f1)"
  [ -n "$n" ] && [ "$n" -gt "$limit" ] || continue
  # raw +/- would count comments too: compare code lines before and after
  was="$(git show "HEAD:$f" 2>/dev/null | fk_code_lines "$f" | cut -d' ' -f1)"
  case "$was" in ''|*[!0-9]*) was=0 ;; esac
  if [ "$n" -gt "$was" ]; then
    fk_warn "WARNING: $f has $n code lines (>$limit, comments and blanks excluded) and this commit grew it (+$((n - was))) -- consider a split. Does not block."
  fi
done
exit 0
