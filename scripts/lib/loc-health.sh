# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# loc-health: repo-wide file-size audit (sourced by install.sh). The pre-commit
# loc-warning covers the diff; this covers the tree. Advisory, never blocks.
# Counts code lines (fk_code_lines): comments and blanks do not count toward the
# limit, and a file whose comments rival its code is flagged on its own.

FK_COMMENT_MIN=40     # comment lines before the ratio matters (a short header is fine)
FK_COMMENT_RATIO=40   # percent of non-blank lines that are comments

# data, fixtures and build output: long is fine there, nobody splits them (CS-01)
_LOC_DATA="$FK_DATA_DIRS"'|(^|/)migrations/.*\.sql$|(openapi|swagger)[^/]*\.ya?ml$|(^|/)go\.(work\.)?sum$|\.(json|jsonl|ndjson|geojson|csv|tsv|icns|avif|heic|otf|wasm|sqlite|db)$'

_loc_limit() { # $1 = repo root; prints the numeric limit (default 500)
  local raw
  raw="$(fk_config_get loc_limit "$1")"
  # a repo on repokit keeps the same number under limits: in .repokit.yml
  [[ "$raw" =~ ^[0-9]+$ || ! -f "$1/.repokit.yml" ]] || raw="$(awk '/^[^ #]/ { on = /^limits:/ }
    on && /^[ ]+file_lines:/ { sub(/.*file_lines:[ ]*/, ""); sub(/[^0-9].*/, ""); print; exit }' "$1/.repokit.yml")"
  [[ "$raw" =~ ^[0-9]+$ ]] && printf '%s\n' "$raw" || printf '500\n'
}

_loc_exempt() { # $1 = repo root -> "glob<TAB>until<TAB>reason" per file the owner lets be long
  # loc_exempt: in the config block of CLAUDE.md, one per line: - <glob> (until YYYY-MM-DD): <reason>
  fk_config_block "$1" | awk '/^[^ #-]/ { on = /^loc_exempt:/; next } on && /^ *- / { sub(/^ *- +/, ""); print }' \
    | sed -E "s/^[\"'](.*)[\"']\$/\\1/; s/^(.+) \\(until ([0-9]{4}-[0-9]{2}-[0-9]{2})\\): *([^ ].*)\$/\\1	\\2	\\3/"
}

_loc_not_source() { # $1 = root, $2 = file; 0 when no person wrote it: binary, or marked as generated
  env LC_ALL=C grep -qI '' "$1/$2" 2>/dev/null || return 0
  # the mark opens the line or is about "this file": a script that says it writes generated files is source
  head -5 "$1/$2" | env LC_ALL=C grep -qiE '(^[^a-z@]*|this file (is|was|has been) ([a-z]+ )*)(@generated|auto(matically |-| )?generated( (by|from|file)([^a-z]|$)|[.]))|code generated .*do not edit' && return 0
  git -C "$1" check-attr linguist-generated linguist-vendored -- "$2" 2>/dev/null | grep -qE ': (set|true)$'
}

_loc_blocks() { # $1 = root, files on stdin -> "lines<TAB>file:line" per run of more than 3 comment lines
  # one awk for all: one per file was most of the run time. ./ keeps a name with = from being an assignment
  # shellcheck disable=SC2016  # awk code, not shell
  (cd "$1" && sed 's|^|./|' | tr '\n' '\0' | env LC_ALL=C xargs -0 awk '
    function out(end) { if (n > 3) print n "\t" f ":" end - n; n = 0 }
    FNR == 1 { out(last + 1); f = substr(FILENAME, 3)
      re = f ~ /(\.(py|sh|bash|zsh|rb|yml|yaml|toml)|Makefile|Dockerfile)$/ ? "^[ \t]*#([^!]|$)" : f ~ /\.(sql|lua)$/ ? "^[ \t]*--" : "^[ \t]*(//|/[*]|[*]([ \t/]|$))" }
    { last = FNR } $0 ~ re { n++; next } { out(FNR) } END { out(last + 1) }')
}

_print_ranked() { # $1 = "n<TAB>file" lines; largest first, max 40
  printf '%s' "$1" | sort -rn | head -40 | while IFS='	' read -r n f; do
    [[ -n "$f" ]] && printf '      %6s  %s\n' "$n" "$f"
  done
}

run_loc_health() {
  local target="." warn="" blocks=0 usage="usage: flowkit loc-health [--warn <lines>] [--comments] [path]"
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --warn) [[ "${2:-}" =~ ^[1-9][0-9]*$ ]] || die "loc-health: --warn takes a number of lines ($usage)"; warn="$2"; shift 2 ;;
      --comments) blocks=1; shift ;;
      -?*) die "loc-health: unknown flag: $1 ($usage)" ;;
      *) target="$1"; shift ;;
    esac
  done
  target="$(cd "$target" 2>/dev/null && pwd)" || die "loc-health: not a directory: $target"
  local limit; limit="$(_loc_limit "$target")"
  [[ -n "$warn" ]] || { warn="$(fk_config_get loc_warn "$target")"; [[ "$warn" =~ ^[0-9]+$ ]] || warn="$limit"; }
  echo "-- loc-health ($target, limit ${limit} code lines, comments and blanks excluded)"

  # tracked files (respects .gitignore); fall back to a find walk outside git.
  local -a files=(); local f
  if git -C "$target" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    while IFS= read -r f; do files+=("$f"); done < <(git -C "$target" ls-files 2>/dev/null)
  else
    while IFS= read -r f; do files+=("${f#"$target"/}"); done < <(find "$target" \
      -type d \( -name node_modules -o -name .git -o -name dist -o -name build -o -name target \) -prune \
      -o -type f -print 2>/dev/null)
  fi

  local over="" near="" heavy="" skipped="" code com read_n=0 is_over is_near is_heavy
  local exempt="" expired="" bad="" rules today glob till why
  local -a read_files=()
  rules="$(_loc_exempt "$target")"; today="$(date +%F)"
  bad="$(grep -v '	' <<<"$rules" || true)"; rules="$(grep '	' <<<"$rules" || true)"
  # a [[ =~ ]] match instead of a grep per file: forks were most of the run time
  shopt -s nocasematch
  for f in ${files[@]+"${files[@]}"}; do
    [[ "$f" =~ $FK_LOC_SKIP || "$f" =~ $_LOC_DATA ]] && continue
    [[ -f "$target/$f" ]] || continue
    read -r code com < <(fk_code_lines "$f" < "$target/$f" 2>/dev/null)
    [[ "$code" =~ ^[0-9]+$ && "$com" =~ ^[0-9]+$ ]] || continue
    read_n=$((read_n + 1)); is_over=0; is_near=0; is_heavy=0
    if [[ "$code" -gt "$limit" ]]; then is_over=1; elif [[ "$code" -ge "$warn" && "$warn" -lt "$limit" ]]; then is_near=1; fi
    [[ "$com" -ge "$FK_COMMENT_MIN" && $((com * 100)) -ge $((FK_COMMENT_RATIO * (code + com))) ]] && is_heavy=1
    # only a file about to be reported pays for the forks that tell written from generated
    if (( is_over + is_near + is_heavy > 0 )) && _loc_not_source "$target" "$f"; then skipped+="$code	$f"$'\n'; continue; fi
    read_files+=("$f")
    if (( is_over + is_near > 0 )) && [[ -n "$rules" ]]; then
      while IFS='	' read -r glob till why; do
        # shellcheck disable=SC2053  # a glob on purpose
        [[ "$f" == $glob ]] || continue
        if [[ "$till" < "$today" ]]; then (( is_over )) && expired+="$code	$f (until $till: $why)"$'\n'
        else (( is_over )) && exempt+="$code	$f (until $till: $why)"$'\n'; is_over=0; is_near=0; fi
        break
      done <<<"$rules"
    fi
    (( is_over )) && over+="$code	$f"$'\n'
    (( is_near )) && near+="$code	$f"$'\n'
    (( is_heavy )) && heavy+="$com	$f"$'\n'
  done
  shopt -u nocasematch
  if [[ "$read_n" -eq 0 ]]; then
    echo "loc-health: not run: ${#files[@]} file(s) seen and none counts as code."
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
  if [[ -n "$exempt" ]]; then
    echo "  - exempt by decision: $(grep -c . <<<"${exempt%$'\n'}") file(s) over the limit (loc_exempt):"
    _print_ranked "$exempt"
  fi
  if [[ -n "$expired" ]]; then
    echo "  ! exemption ended, counted again:"
    _print_ranked "$expired"
  fi
  if [[ -n "$bad" ]]; then
    echo "  ! loc_exempt line(s) not read, each needs \"- <file> (until YYYY-MM-DD): <reason>\":"
    while IFS= read -r f; do echo "      $f"; done <<<"$bad"
  fi
  if [[ -n "$near" ]]; then
    echo "  - $(printf '%s' "$near" | grep -c .) file(s) near the limit ($warn to $limit code lines), plan the split:"
    _print_ranked "$near"
  fi
  if [[ "$heavy_n" -gt 0 ]]; then
    echo "  ! $heavy_n file(s) where comments are ${FK_COMMENT_RATIO}%+ of the lines (comment lines):"
    _print_ranked "$heavy"
  fi
  if (( blocks )); then
    local long; long="$( (( ${#read_files[@]} )) && printf '%s\n' "${read_files[@]}" | _loc_blocks "$target" || true)"
    if [[ -n "$long" ]]; then
      echo "  - $(grep -c . <<<"$long") comment block(s) over 3 lines (lines, where it starts; license headers and public API docs are fine):"
      _print_ranked "$long"
    else echo "  ok no comment block over 3 lines"; fi
  fi
  if [[ -n "$skipped" ]]; then
    echo "  - not counted, binary or marked as generated:"
    _print_ranked "$skipped"
  fi
  echo "--"
  if [[ "$over_n" -gt 0 || "$heavy_n" -gt 0 ]]; then
    [[ "$over_n" -gt 0 ]] && echo "ALERT: files above the $limit-line rule -- consider splitting the largest."
    [[ "$heavy_n" -gt 0 ]] && echo "ALERT: comment-heavy files -- trim to WHY-only notes, move explanations to docs/."
    echo "  Advisory only -- this never blocks. Per-repo limit: loc_limit in CLAUDE.md preship config; a file the owner keeps long: loc_exempt there."
  else
    echo "ok loc-health: every file within the $limit-line rule$([[ -n "$exempt" ]] && echo ", or exempt by decision"), no comment-heavy files"
  fi
  exit 0
}
