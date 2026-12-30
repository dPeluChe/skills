# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# loc-health: repo-wide file-size audit (sourced by install.sh). The pre-commit
# loc-warning covers the diff; this covers the tree. Advisory, never blocks.
# Counts code lines (fk_code_lines): comments and blanks do not count toward the
# limit, and a file whose comments rival its code is flagged on its own.

FK_COMMENT_MIN=40     # comment lines before the ratio matters (a short header is fine)
FK_COMMENT_RATIO=40   # percent of non-blank lines that are comments

_loc_limit() { # $1 = repo root; prints the numeric limit (default 500)
  local raw
  raw="$(fk_config_get loc_limit "$1")"
  [[ "$raw" =~ ^[0-9]+$ ]] && printf '%s\n' "$raw" || printf '500\n'
}

_print_ranked() { # $1 = "n<TAB>file" lines; largest first, max 40
  printf '%s' "$1" | sort -rn | head -40 | while IFS='	' read -r n f; do
    [[ -n "$f" ]] && printf '      %6s  %s\n' "$n" "$f"
  done
}

run_loc_health() {
  local target="${1:-.}"
  target="$(cd "$target" 2>/dev/null && pwd)" || die "loc-health: not a directory: ${1:-.}"
  local limit; limit="$(_loc_limit "$target")"
  echo "-- loc-health ($target, limit ${limit} code lines, comments and blanks excluded)"

  # tracked files (respects .gitignore); fall back to a find walk outside git.
  local -a files=(); local f
  if git -C "$target" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    while IFS= read -r f; do files+=("$f"); done < <(git -C "$target" ls-files 2>/dev/null)
  else
    while IFS= read -r f; do files+=("${f#"$target"/}"); done < <(find "$target" \
      -type d \( -name node_modules -o -name .git -o -name dist -o -name build \) -prune \
      -o -type f -print 2>/dev/null)
  fi

  local over="" heavy="" code com read_n=0
  # a [[ =~ ]] match instead of a grep per file: forks were most of the run time
  shopt -s nocasematch
  for f in ${files[@]+"${files[@]}"}; do
    [[ "$f" =~ $FK_LOC_SKIP ]] && continue
    [[ -f "$target/$f" ]] || continue
    read -r code com < <(fk_code_lines "$f" < "$target/$f" 2>/dev/null)
    [[ "$code" =~ ^[0-9]+$ && "$com" =~ ^[0-9]+$ ]] || continue
    read_n=$((read_n + 1))
    [[ "$code" -gt "$limit" ]] && over+="$code	$f"$'\n'
    if [[ "$com" -ge "$FK_COMMENT_MIN" && $((com * 100)) -ge $((FK_COMMENT_RATIO * (code + com))) ]]; then
      heavy+="$com	$f"$'\n'
    fi
  done
  shopt -u nocasematch
  if [[ "$read_n" -eq 0 ]]; then
    echo "loc-health: not run: no tracked code file was read here (${#files[@]} file(s) seen, none of them code)."
    exit 2
  fi

  local over_n heavy_n
  over_n="$(printf '%s' "$over" | grep -c . || true)"
  heavy_n="$(printf '%s' "$heavy" | grep -c . || true)"
  if [[ "$over_n" -gt 0 ]]; then
    echo "  ! $over_n file(s) over $limit code lines (largest first):"
    _print_ranked "$over"
  else
    echo "  ok no files over $limit code lines"
  fi
  if [[ "$heavy_n" -gt 0 ]]; then
    echo "  ! $heavy_n file(s) where comments are ${FK_COMMENT_RATIO}%+ of the lines (comment lines):"
    _print_ranked "$heavy"
  fi
  echo "--"
  if [[ "$over_n" -gt 0 || "$heavy_n" -gt 0 ]]; then
    [[ "$over_n" -gt 0 ]] && echo "ALERT: files above the $limit-line rule -- consider splitting the largest."
    [[ "$heavy_n" -gt 0 ]] && echo "ALERT: comment-heavy files -- trim to WHY-only notes, move explanations to docs/."
    echo "  Advisory only -- this never blocks. Per-repo limit: loc_limit in CLAUDE.md preship config."
  else
    echo "ok loc-health: every file within the $limit-line rule, no comment-heavy files"
  fi
  exit 0
}
