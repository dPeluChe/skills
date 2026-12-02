# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# design-health: does DESIGN.md (google-labs-code/design.md format) still tell the truth?
# Findings: no frontmatter or name, duplicate or out-of-order sections, token refs that resolve
# to nothing, @-references to missing files. Notes: colors that no tracked style or token file
# contains, missing colors/typography, no Do's and Don'ts, a file long enough to stop being read.
# Exit 0 clean, 1 findings, 2 not run (no DESIGN.md, not a repo).

_dg_flatten() { # $1 = DESIGN.md -> "path<US>value" per scalar, "LIST<US>path<US>item" per list item,
  # "FLOW<US>path" for an inline { k: v } mapping (block style only; reported as a finding)
  awk -v us=$'\037' '
    { sub(/\r$/, "") }
    NR == 1 { if ($0 !~ /^---[ \t]*$/) exit; fm = 1; next }
    fm && /^---[ \t]*$/ { exit }
    /^[ \t]*(#|$)/ { next }
    {
      line = $0; match(line, /^ */); ind = RLENGTH; line = substr(line, ind + 1)
      while (n > 0 && sind[n] >= ind) n--
      path = ""; for (k = 1; k <= n; k++) path = path (path == "" ? "" : ".") skey[k]
      if (line ~ /^- /) {
        item = substr(line, 3); lpath = path; lind = ind
        if (item ~ /^section:[ \t]*/) sub(/^section:[ \t]*/, "", item)
        else if (item ~ /^[A-Za-z_-]+:/) next
        if (item !~ /^["\047]/) sub(/[ \t]+#.*$/, "", item)
        gsub(/^["\047]|["\047][ \t]*$/, "", item)
        print "LIST" us path us item; next
      }
      if (!match(line, /^("[^"]*"|\047[^\047]*\047|[^:]+):/)) next
      key = substr(line, 1, RLENGTH - 1); gsub(/^["\047]|["\047]$/, "", key)
      val = substr(line, RLENGTH + 1); sub(/^[ \t]+/, "", val)
      if (val ~ /^"/) { match(val, /^"[^"]*"/); val = substr(val, 2, RLENGTH - 2) }
      else if (val ~ /^\047/) { match(val, /^\047[^\047]*\047/); val = substr(val, 2, RLENGTH - 2) }
      else { sub(/[ \t]+#.*$/, "", val); sub(/[ \t]+$/, "", val) }
      full = path (path == "" ? "" : ".") key
      if (key == "section" && path == lpath && ind > lind) { print "LIST" us path us val; next }
      if (val ~ /^\{.*:.*\}$/) { print "FLOW" us full; next }
      if (val == "") { n++; sind[n] = ind; skey[n] = key; next }
      print full us val
    }' "$1"
}

_dg_sections() { # $1 = DESIGN.md -> "line<US>canonical index<US>heading" for each ## outside fences
  awk -v us=$'\037' '
    /^[ \t]*(```|~~~)/ { fence = !fence; next }
    fence || !/^## / { next }
    {
      h = tolower(substr($0, 4)); sub(/[ \t]+$/, "", h); i = 0
      if (h == "overview" || h == "brand & style") i = 1
      else if (h == "colors") i = 2
      else if (h == "typography") i = 3
      else if (h == "layout" || h == "layout & spacing") i = 4
      else if (h == "elevation & depth" || h == "elevation") i = 5
      else if (h == "shapes") i = 6
      else if (h ~ /^motion( & micro-interactions?)?$/) i = 7
      else if (h == "voice & content strategy") i = 8
      else if (h == "components") i = 9
      else if (h == "do\047s and don\047ts" || h == "dos and donts" || h == "do\342\200\231s and don\342\200\231ts") i = 10
      print NR us i us substr($0, 4)
    }' "$1"
}

_dg_atrefs() { # $1 = DESIGN.md -> "line<US>path" for each `@path.ext[#frag]` code span outside fences
  awk -v us=$'\037' '
    /^[ \t]*(```|~~~)/ { fence = !fence; next }
    fence { next }
    {
      s = $0
      while (match(s, /`@[^` \t]+\.[A-Za-z0-9]+(#[^` \t]*)?`/)) {
        t = substr(s, RSTART + 2, RLENGTH - 3); sub(/#.*$/, "", t)
        print NR us t
        s = substr(s, RSTART + RLENGTH)
      }
    }' "$1"
}

_dg_corpus() { # tracked style/token sources, lowercased, spaces removed, to $1
  git ls-files -z -- '*.css' '*.scss' '*.sass' '*.less' '*.ts' '*.tsx' '*.js' '*.jsx' '*.mjs' \
      '*.cjs' '*.json' '*.astro' '*.vue' '*.svelte' '*.swift' '*.kt' '*.xml' 2>/dev/null \
    | { grep -zvE '(^|/)(node_modules|dist|build|\.next|vendor)/|package-lock\.json$' || true; } \
    | xargs -0 cat 2>/dev/null | tr '[:upper:]' '[:lower:]' | tr -d ' \t' > "$1" || true
}

run_design_health() {
  local target="${1:-.}" root file
  root="$(git -C "$target" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x design-health: not a git repo: $target" >&2; return 2; }
  cd "$root" || return 2
  file="${DESIGN_FILE:-DESIGN.md}"
  if [[ ! -f "$file" ]]; then
    echo "-- design-health: no $file at the repo root (the design-guide skill writes one)"
    return 2
  fi
  echo "-- design-health ($root/$file)"

  local findings=0 flat lines
  flat="$(_dg_flatten "$file")"
  lines="$(wc -l < "$file" | tr -d ' ')"
  if [[ "$(head -1 "$file" | tr -d '\r')" != "---" ]]; then
    echo "  x no YAML frontmatter: tokens are what tools and ui-review read"; findings=1
  elif ! grep -q $'^name\037' <<<"$flat"; then
    echo "  x frontmatter has no name"; findings=1
  fi

  local flow
  flow="$(awk -F$'\037' '$1 == "FLOW" { print $2 }' <<<"$flat")"
  [[ -n "$flow" ]] && { echo "  x inline { } mapping at $(tr '\n' ' ' <<<"$flow"): write groups in block style"; findings=1; }

  local omitted cat
  omitted="$(awk -F$'\037' '$1 == "LIST" && $2 == "omitted" { print $3 }' <<<"$flat")"
  for cat in colors typography; do
    grep -q "^$cat\." <<<"$flat" || grep -qx "$cat" <<<"$omitted" \
      || echo "   note: no $cat tokens and not listed under omitted:"
  done

  local secs dup prev=0 ln idx head
  secs="$(_dg_sections "$file")"
  dup="$(awk -F$'\037' '$2 > 0 { c[$2]++; if (c[$2] == 2) print $3 }' <<<"$secs")"
  [[ -n "$dup" ]] && { echo "  x duplicate section: $dup"; findings=1; }
  while IFS=$'\037' read -r ln idx head; do
    [[ -z "$idx" || "$idx" == 0 ]] && continue
    if (( idx < prev )); then echo "  x $file:$ln '## $head' is out of the spec order"; findings=1; fi
    prev=$idx
  done <<<"$secs"
  awk -F$'\037' '$2 == 10 { f = 1 } END { exit !f }' <<<"$secs" \
    || echo "   note: no '## Do's and Don'ts' (ui-review reads Stop using / Preferences there)"

  local paths ref p
  paths="$(awk -F$'\037' '$1 != "LIST" && $1 != "FLOW" { print $1 }' <<<"$flat")"
  while IFS= read -r ref; do
    [[ -z "$ref" ]] && continue
    p="${ref#\{}"; p="${p%\}}"
    awk -v p="$p" '$0 == p || index($0, p ".") == 1 { ok = 1; exit } END { exit !ok }' <<<"$paths" \
      || { echo "  x token ref {$p} resolves to nothing"; findings=1; }
  done < <(awk -F$'\037' '$1 != "LIST" && $1 != "FLOW" && $1 !~ /^(name|description)$/ { print $2 }' <<<"$flat" \
             | grep -oE '\{[A-Za-z0-9_.-]+\}' | sort -u)

  local base; base="$(dirname "$file")"
  while IFS=$'\037' read -r ln p; do
    [[ -z "$p" ]] && continue
    if [[ "$p" == /* || "$p" == ../* || "$p" == */../* ]]; then
      echo "  x $file:$ln @$p points outside the DESIGN.md folder"; findings=1
    elif [[ ! -e "$base/$p" ]]; then
      echo "  x $file:$ln @$p does not exist"; findings=1
    fi
  done < <(_dg_atrefs "$file")

  local corpus key val norm drift=0
  corpus="$(mktemp)"; _dg_corpus "$corpus"
  if [[ -s "$corpus" ]]; then
    while IFS=$'\037' read -r key val; do
      [[ "$key" == colors.* && -n "$val" && "$val" != \{* ]] || continue
      norm="$(tr '[:upper:]' '[:lower:]' <<<"$val" | tr -d ' \t')"
      grep -qF -- "$norm" "$corpus" || { echo "   note: $key ($val) appears in no tracked style or token file"; drift=$((drift + 1)); }
    done <<<"$flat"
  else
    echo "   note: no tracked style or token files yet: a seed guide, colors not checked against code"
  fi
  rm -f "$corpus"
  (( lines > 400 )) && echo "   note: $lines lines; agents skim long guides: move detail to @-referenced files"

  if [[ "$findings" == 0 ]]; then
    echo "ok design-health: $file holds up$( ((drift)) && echo " ($drift color note(s))")"
  else
    echo "x design-health: findings above"
  fi
  return "$findings"
}
