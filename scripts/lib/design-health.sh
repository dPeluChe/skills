# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# design-health: does DESIGN.md (google-labs-code/design.md format) still tell the truth?
# Findings: frontmatter missing, unparseable or without name, duplicate or out-of-order sections,
# token refs and @-file refs that resolve to nothing, component text/background pairs under WCAG
# contrast. Notes: colors no tracked style or token file contains, missing colors/typography,
# half a text/background pair, no Do's and Don'ts, a guide over 300 lines.
# Exit 0 clean, 1 findings, 2 not run (no DESIGN.md, no YAML parser, not a repo).

# Frontmatter through a real YAML parser (PyYAML, else Ruby's stdlib Psych). Prints
# FM | ERR<US>msg | VAL<US>path<US>value | LIST<US>path<US>item (omitted: sections, plain lists).
_DG_PY='
import sys, yaml
lines = open(sys.argv[1], encoding="utf-8").read().replace("\r\n", "\n").split("\n")
if not lines or lines[0].strip() != "---": sys.exit(0)
end = next((i for i in range(1, len(lines)) if lines[i].strip() == "---"), None)
if end is None: print("ERR\x1fno closing --- for the frontmatter"); sys.exit(0)
try: data = yaml.safe_load("\n".join(lines[1:end])) or {}
except yaml.YAMLError as e: print("ERR\x1f" + str(e).splitlines()[0]); sys.exit(0)
if not isinstance(data, dict): print("ERR\x1ffrontmatter is not a mapping"); sys.exit(0)
print("FM")
def walk(v, p):
    if isinstance(v, dict) and len(v) == 1 and list(v.values())[0] is None and p:
        print("VAL\x1f" + p + "\x1f{" + str(list(v)[0]) + "}")
    elif isinstance(v, dict):
        for k, x in v.items(): walk(x, f"{p}.{k}" if p else str(k))
    elif isinstance(v, list):
        for x in v:
            s = x.get("section") if isinstance(x, dict) else x
            if s is not None and not isinstance(s, (dict, list)): print(f"LIST\x1f{p}\x1f{s}")
    else: print("VAL\x1f" + p + "\x1f" + ("" if v is None else str(v)))
walk(data, "")
'
_DG_RB='
require "yaml"
l = File.read(ARGV[0], encoding: "utf-8").gsub("\r\n", "\n").split("\n", -1)
exit 0 unless l[0] && l[0].strip == "---"
e = (1...l.size).find { |i| l[i].strip == "---" }
(puts "ERR\x1fno closing --- for the frontmatter"; exit 0) unless e
begin d = YAML.safe_load(l[1...e].join("\n")) || {}
rescue Psych::Exception => x then puts "ERR\x1f#{x.message.lines.first.strip}"; exit 0 end
(puts "ERR\x1ffrontmatter is not a mapping"; exit 0) unless d.is_a?(Hash)
puts "FM"
w = lambda do |v, p|
  case v
  when Hash
    if v.size == 1 && v.values[0].nil? && !p.empty? then puts "VAL\x1f#{p}\x1f{#{v.keys[0]}}"
    else v.each { |k, x| w.call(x, p.empty? ? k.to_s : "#{p}.#{k}") } end
  when Array then v.each { |x| s = x.is_a?(Hash) ? x["section"] : x; puts "LIST\x1f#{p}\x1f#{s}" unless s.nil? || s.is_a?(Hash) || s.is_a?(Array) }
  else puts "VAL\x1f#{p}\x1f#{v}"
  end
end
w.call(d, "")
'

_dg_tokens() { # $1 = DESIGN.md; exit 3 when no parser is available
  if python3 -c 'import yaml' 2>/dev/null; then python3 -c "$_DG_PY" "$1"
  elif ruby -ryaml -e '' 2>/dev/null; then ruby -e "$_DG_RB" "$1"
  else return 3; fi
}

_dg_body() { # $1 = DESIGN.md -> "x<US>msg" findings and "n<US>msg" notes from the Markdown body
  awk -v us=$'\037' -v f="$1" '
    function idx(h) {
      h = tolower(h); sub(/[ \t]+$/, "", h)
      if (h == "overview" || h == "brand & style") return 1
      if (h == "colors") return 2
      if (h == "typography") return 3
      if (h == "layout" || h == "layout & spacing") return 4
      if (h == "elevation & depth" || h == "elevation") return 5
      if (h == "shapes") return 6
      if (h ~ /^motion( & micro-interactions?)?$/) return 7
      if (h == "voice & content strategy") return 8
      if (h == "components") return 9
      if (h ~ /^do.?s and don.?ts$/ || h == "do\342\200\231s and don\342\200\231ts") return 10
      return 0
    }
    { sub(/\r$/, "") }
    NR == 1 && /^---[ \t]*$/ { fm = 1; next }
    fm { if (/^---[ \t]*$/) fm = 0; next }
    /^[ \t]*(```|~~~)/ { fence = !fence; next }
    fence { next }
    /^## / {
      h = substr($0, 4); i = idx(h)
      if (i) {
        if (++seen[i] == 2) print "x" us "duplicate section: " h
        if (i < prev) print "x" us f ":" NR " \047## " h "\047 is out of the spec order"
        prev = i
      }
    }
    {
      s = $0
      while (match(s, /`@[^` \t]+\.[A-Za-z0-9]+(#[^` \t]*)?`/)) {
        t = substr(s, RSTART + 2, RLENGTH - 3); sub(/#.*$/, "", t)
        print "@" us NR us t
        s = substr(s, RSTART + RLENGTH)
      }
    }
    END { if (!seen[10]) print "n" us "no \047## Do\047s and Don\047ts\047 (ui-review reads Stop using / Preferences there)"
          if (NR > 300) print "n" us NR " lines; agents skim long guides: move detail to @-referenced files" }' "$1"
}

_dg_corpus() { # tracked style/token sources, lowercased, spaces removed, on stdout
  git ls-files -z -- '*.css' '*.scss' '*.sass' '*.less' '*.ts' '*.tsx' '*.js' '*.jsx' '*.mjs' \
      '*.cjs' '*.json' '*.astro' '*.vue' '*.svelte' '*.swift' '*.kt' '*.xml' 2>/dev/null \
    | { grep -zvE '(^|/)(node_modules|dist|build|\.next|vendor)/|package-lock\.json$' || true; } \
    | xargs -0 cat 2>/dev/null | tr '[:upper:]' '[:lower:]' | tr -d ' \t' || true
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
  local tok rc=0
  tok="$(_dg_tokens "$file")" || rc=$?
  if [[ "$rc" == 3 ]]; then
    echo "-- design-health: not run: needs python3 with PyYAML, or ruby, to read the frontmatter"
    return 2
  fi
  echo "-- design-health ($root/$file)"

  local findings=0 err vals
  err="$(awk -F$'\037' '$1 == "ERR" { print $2; exit }' <<<"$tok")"
  vals="$(awk -F$'\037' '$1 == "VAL" { print $2 "\037" $3 }' <<<"$tok")"
  if [[ -n "$err" ]]; then
    echo "  x frontmatter does not parse: $err"; findings=1
  elif ! grep -qx 'FM' <<<"$tok"; then
    echo "  x no YAML frontmatter: tokens are what tools and ui-review read"; findings=1
  elif ! grep -q $'^name\037.' <<<"$vals"; then
    echo "  x frontmatter has no name"; findings=1
  fi
  local cat
  for cat in colors typography; do
    grep -q "^$cat\." <<<"$vals" || grep -qx $'LIST\037omitted\037'"$cat" <<<"$tok" \
      || echo "   note: no $cat tokens and not listed under omitted:"
  done

  local refs
  refs="$(awk -F$'\037' 'NR == FNR { p[$1] = 1; n = split($1, a, "."); s = a[1]; for (i = 2; i <= n; i++) { p[s] = 1; s = s "." a[i] }; next }
           { v = $2; while (match(v, /\{[A-Za-z0-9_.-]+\}/)) { r = substr(v, RSTART + 1, RLENGTH - 2); if (!(r in p)) print r; v = substr(v, RSTART + RLENGTH) } }' \
           <(printf '%s\n' "$vals") <(grep -vE $'^(name|description)\037' <<<"$vals") | sort -u)"
  if [[ -n "$refs" ]]; then
    while IFS= read -r p; do echo "  x token ref {$p} resolves to nothing"; done <<<"$refs"; findings=1
  fi

  local pairs
  if command -v python3 >/dev/null 2>&1; then
    pairs="$(python3 -I "$SCRIPT_DIR/lib/design_contrast.py" <<<"$vals")"
  else
    pairs=$'n\037component contrast not checked: needs python3'
  fi

  local kind a b base
  base="$(dirname "$file")"
  while IFS=$'\037' read -r kind a b; do
    case "$kind" in
      x) echo "  x $a"; findings=1 ;;
      n) echo "   note: $a" ;;
      @) if [[ "$b" == /* || "$b" == ../* || "$b" == */../* ]]; then echo "  x $file:$a @$b points outside the DESIGN.md folder"; findings=1
         elif [[ ! -e "$base/$b" ]]; then echo "  x $file:$a @$b does not exist"; findings=1; fi ;;
    esac
  done < <(_dg_body "$file"; printf '%s\n' "$pairs")

  local colors corpus found
  colors="$(awk -F$'\037' '$1 ~ /^colors\./ && $2 != "" && $2 !~ /^\{/ { v = tolower($2); gsub(/[ \t]/, "", v); print $1 "\037" $2 "\037" v }' <<<"$vals")"
  if [[ -n "$colors" ]]; then
    corpus="$(_dg_corpus)"
    if [[ -z "$corpus" ]]; then
      echo "   note: no tracked style or token files yet: a seed guide, colors not checked against code"
    else
      found="$(grep -oFf <(cut -d$'\037' -f3 <<<"$colors") <<<"$corpus" | sort -u || true)"
      awk -F$'\037' 'NR == FNR { f[$0] = 1; next } !($3 in f) { print "   note: " $1 " (" $2 ") appears in no tracked style or token file" }' \
        <(printf '%s\n' "$found") <(printf '%s\n' "$colors")
    fi
  fi

  if [[ "$findings" == 0 ]]; then echo "ok design-health: $file holds up"
  else echo "x design-health: findings above"; fi
  return "$findings"
}
