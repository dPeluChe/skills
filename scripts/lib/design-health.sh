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

# Component pairs: VAL lines on stdin -> "x<US>msg" (under WCAG) and "n<US>msg" (half a pair, unreadable).
_DG_CONTRAST_PY='
import math, re, sys
vals = dict(l.rstrip("\n").split("\x1f", 1) for l in sys.stdin if "\x1f" in l)
def res(v, d=0):
    m = re.fullmatch(r"\{([A-Za-z0-9_.-]+)\}", (v or "").strip())
    if not m: return (v or "").strip() or None
    return res(vals.get(m.group(1)), d + 1) if d < 8 else None
def num(s, scale=1.0):
    s = s.strip()
    return float(s[:-1]) / 100 * scale if s.endswith("%") else float(re.sub(r"deg$", "", s))
def enc(c):
    c = min(max(c, 0.0), 1.0)
    return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
def color(v): # channels clamped: an out-of-range rgb() must not reach lum() as a negative power
    c = parse(v)
    return c and [min(max(x, 0.0), 1.0) for x in c]
def parse(v):
    v = v.strip().lower()
    m = re.fullmatch(r"#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})", v)
    if m:
        h = m.group(1)
        if len(h) in (3, 4): h = "".join(c * 2 for c in h)
        p = [int(h[i:i + 2], 16) / 255 for i in range(0, len(h), 2)]
        return (p + [1.0])[:4]
    m = re.fullmatch(r"(rgba?|hsla?|oklch|oklab)\((.*)\)", v)
    if not m: return None
    f, body = m.groups()
    parts = re.split(r"[\s,/]+", body.strip())
    if len(parts) not in (3, 4): return None
    try:
        a = num(parts[3]) if len(parts) > 3 else 1.0
        if f.startswith("rgb"): return [num(x, 255) / 255 for x in parts[:3]] + [a]
        if f.startswith("hsl"):
            h, s, l = num(parts[0]) % 360, num(parts[1]), num(parts[2])
            k = lambda n: (n + h / 30) % 12
            c = s * min(l, 1 - l)
            return [l - c * max(-1, min(k(n) - 3, 9 - k(n), 1)) for n in (0, 8, 4)] + [a]
        L = num(parts[0])
        if f == "oklch":
            C, H = num(parts[1], 0.4), num(parts[2])
            A, B = C * math.cos(math.radians(H)), C * math.sin(math.radians(H))
        else: A, B = num(parts[1], 0.4), num(parts[2], 0.4)
        l_ = (L + 0.3963377774 * A + 0.2158037573 * B) ** 3
        m_ = (L - 0.1055613458 * A - 0.0638541728 * B) ** 3
        s_ = (L - 0.0894841775 * A - 1.2914855480 * B) ** 3
        lin = (4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_,
               -1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_,
               -0.0041960863 * l_ - 0.7034186147 * m_ + 1.7076147010 * s_)
        return [enc(c) for c in lin] + [a]
    except (ValueError, IndexError): return None
def over(t, b): return [t[i] * t[3] + b[i] * (1 - t[3]) for i in range(3)] + [1.0]
def lum(c):
    g = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c[:3]]
    return 0.2126 * g[0] + 0.7152 * g[1] + 0.0722 * g[2]
def px(v):
    m = re.fullmatch(r"(\d+(?:\.\d+)?|\.\d+)(px|rem|em)?", (v or "").strip())
    return float(m.group(1)) * (16 if m.group(2) in ("rem", "em") else 1) if m else 0.0
comps = sorted({k.split(".")[1] for k in vals if k.startswith("components.") and k.count(".") >= 2})
for n in comps:
    if n.endswith("-disabled"): continue
    p = "components." + n
    fg_v, bg_v = vals.get(p + ".textColor"), vals.get(p + ".backgroundColor")
    if not fg_v and not bg_v: continue
    if not (fg_v and bg_v):
        has, lacks = ("textColor", "backgroundColor") if fg_v else ("backgroundColor", "textColor")
        print("n\x1f%s has %s but no %s: contrast not checked" % (p, has, lacks)); continue
    fg_r, bg_r = res(fg_v), res(bg_v)
    if fg_r is None or bg_r is None: continue
    fg, bg = color(fg_r), color(bg_r)
    if not fg or not bg:
        print("n\x1f%s: %s on %s is not a color this check reads: contrast not checked" % (p, fg_r, bg_r)); continue
    bg = over(bg, [1.0, 1.0, 1.0, 1.0])
    x, y = sorted((lum(over(fg, bg)), lum(bg)), reverse=True)
    ratio = (x + 0.05) / (y + 0.05)
    t = (vals.get(p + ".typography") or "").strip()
    t = t[1:-1] if t.startswith("{") else ""
    size = px(res(vals.get(p + ".fontSize")) or res(vals.get(t + ".fontSize")))
    w = str(res(vals.get(p + ".fontWeight")) or res(vals.get(t + ".fontWeight")) or "400").lower()
    w = 700 if w == "bold" else float(w) if re.fullmatch(r"[\d.]+", w) else 400
    need = 3.0 if size >= 24 or (size >= 18.66 and w >= 700) else 4.5
    if ratio < need:
        print("x\x1f%s: text %s on %s is %.2f:1, under %g:1 (WCAG 1.4.3)" % (p, fg_r, bg_r, ratio, need))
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
    pairs="$(python3 -c "$_DG_CONTRAST_PY" <<<"$vals")"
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
