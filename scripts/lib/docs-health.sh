# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# docs-health: do the docs still point at things that exist? Checks tracked Markdown for
# relative links that resolve to nothing, docs/ files git ignores, and `make <target>`
# mentions the Makefile lacks. Exit 0 clean, 1 findings, 2 not run. Backticked `docs/...md`
# paths that resolve to nothing are listed as notes only: prose often names another repo's docs.
# History is skipped (docs/ARCHIVED, docs/JOURNAL, docs/TASK_COMPLETED, CHANGELOG): it records
# what was true then and may point at what is gone.

_dh_scan() { # md files on stdin (NUL-free, one per line); prints "kind<TAB>file:line<TAB>target"
  local -a files=()
  local f
  while IFS= read -r f; do [[ -f "$f" ]] && files+=("$f"); done
  [[ ${#files[@]} -eq 0 ]] && return 0
  awk '
    FNR == 1 { fence = 0 }
    /^[ \t]*(```|~~~)/ { fence = !fence; next }
    fence { next }
    {
      line = $0
      s = line
      while (match(s, /`[^`]+`/)) {
        t = substr(s, RSTART + 1, RLENGTH - 2)
        if (t ~ /^(\.\.\/)*docs\/[A-Za-z0-9_.\/-]+\.md$/) printf "path\t%s:%d\t%s\n", FILENAME, FNR, t
        if (t ~ /^make [a-z][A-Za-z0-9_.-]*( |$)/) { split(t, w, " "); printf "make\t%s:%d\t%s\n", FILENAME, FNR, w[2] }
        s = substr(s, RSTART + RLENGTH)
      }
      gsub(/`[^`]*`/, "", line)
      while (match(line, /\]\([^) \t]+/)) {
        t = substr(line, RSTART + 2, RLENGTH - 2)
        line = substr(line, RSTART + RLENGTH)
        sub(/^</, "", t); sub(/>$/, "", t)
        if (t ~ /^[a-zA-Z][a-zA-Z0-9+.-]*:/ || t ~ /^#/ || t ~ /^\// || t ~ /[{}$]/) continue
        sub(/#.*$/, "", t); sub(/\?.*$/, "", t)
        if (t != "") printf "link\t%s:%d\t%s\n", FILENAME, FNR, t
      }
    }' "${files[@]}"
}

_dh_make_targets() { # every Makefile up to two levels down (members of a workspace too) -> targets
  local mk
  while IFS= read -r mk; do cat "$mk"; done < <(find . -maxdepth 3 \( -name Makefile -o -name '*.mk' \) \
      -not -path '*/node_modules/*' 2>/dev/null) \
    | sed -nE 's/^([A-Za-z0-9_.-]+([ \t]+[A-Za-z0-9_.-]+)*)[ \t]*::?([^=]|$).*/\1/p' \
    | tr -s ' \t' '\n' | sed '/^$/d' | sort -u
}

run_docs_health() {
  local target="${1:-.}" root
  root="$(git -C "$target" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x docs-health: not a git repo: $target" >&2; return 2; }
  cd "$root" || return 2
  echo "-- docs-health ($root)"

  local scan
  if ! scan="$(set -o pipefail; git -c core.quotePath=false ls-files -- '*.md' '*.mdx' \
      | { grep -viE '(^|/)(node_modules|vendor)/|(^|/)docs/(ARCHIVED|JOURNAL|TASK_COMPLETED)/|(^|/)CHANGELOG[^/]*$' || true; } \
      | _dh_scan)"; then
    echo "x docs-health: the scan failed; result unknown, not clean"
    return 2
  fi

  local targets has_make=0
  targets="$(_dh_make_targets)"
  [[ -n "$targets" ]] && has_make=1

  local -a found=() notes=()
  local kind at ref file dir resolved
  while IFS=$'\t' read -r kind at ref; do
    [[ -z "$kind" ]] && continue
    file="${at%:*}"; dir="$(dirname "$file")"
    case "$kind" in
      link)
        ref="${ref//%20/ }"
        resolved="$dir/$ref"
        [[ -e "$resolved" ]] || found+=("$at: link to $ref (missing)") ;;
      path)
        if [[ "$ref" == ../* ]]; then resolved="$dir/$ref"; else resolved="$ref"; fi
        [[ -e "$resolved" ]] || notes+=("$at: \`$ref\`") ;;
      make)
        [[ "$has_make" == 1 ]] || continue
        grep -qxF "$ref" <<<"$targets" || found+=("$at: \`make $ref\` (no such target in Makefile)") ;;
    esac
  done <<<"$scan"

  local ignored untracked
  ignored="$(git -c core.quotePath=false ls-files --others --ignored --exclude-standard -- 'docs/' 2>/dev/null \
    | { grep -E '\.mdx?$' || true; } | sort -u)"
  while IFS= read -r f; do
    [[ -n "$f" ]] && found+=("$f: ignored by git (a .gitignore rule drops it; it never reaches the repo)")
  done <<<"$ignored"
  untracked="$(git -c core.quotePath=false ls-files --others --exclude-standard -- 'docs/' 2>/dev/null | grep -cE '\.mdx?$' || true)"

  if [[ ${#found[@]} -eq 0 ]]; then
    echo "ok docs-health: every link, doc path and make target resolves"
  else
    printf '  x %s\n' "${found[@]}" | head -60
    [[ ${#found[@]} -gt 60 ]] && echo "  ... and $(( ${#found[@]} - 60 )) more"
    echo "x docs-health: ${#found[@]} finding(s)"
  fi
  if [[ ${#notes[@]} -gt 0 ]]; then
    echo "  note: ${#notes[@]} backticked doc path(s) name no file here (fine if they mean another repo):"
    printf '    %s\n' "${notes[@]}" | head -15
  fi
  [[ "$untracked" -gt 0 ]] && echo "  note: $untracked untracked doc(s) under docs/ not checked until added"
  [[ ${#found[@]} -eq 0 ]]
}
