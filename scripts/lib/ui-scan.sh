# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# ui-scan: layer 1 of ui-review. Greps tracked UI source for signs a screen was generated on
# defaults, each with a stable rule id and a finding id that survives line moves (rule + file +
# hash of the matched line). Ids listed in .ui-review/ignore.md are dropped and counted.
# Every hit is a candidate for the skill to confirm, never a verdict. Exit 0 none, 1 hits, 2 not run.
# --since <report> also matches a saved ui-review report's ids against this run (fixed/open/new).
# The checks that need more than one line live in ui-checks.sh.

_UI_FONTS='Inter|Geist(Sans)?(Mono)?|Space[ _+-]?Grotesk|Instrument[ _+-]?Serif|Plus[ _+-]?Jakarta[ _+-]?Sans|Fraunces'
# id<TAB>label<TAB>regex (grep -E, case-insensitive)<TAB>unless: a hit whose line also matches is skipped
_UI_RULES=""
IFS= read -r -d '' _UI_RULES <<'RULES' || true
UI-01	violet/indigo gradient or default indigo	(from|via|to)-(indigo|violet|purple|fuchsia)-[0-9]{2,3}|#(6366f1|4f46e5|4338ca|8b5cf6|7c3aed|a855f7)\b
UI-02	gradient text	bg-clip-text[^"'`]*text-transparent|text-transparent[^"'`]*bg-clip-text|background-clip:[[:space:]]*text
UI-03	colored accent stripe on a card	border-[lt]-[3-8][^"'`]*border-[a-z]+-[0-9]00|border-(left|top):[[:space:]]*[3-8]px[[:space:]]+solid
UI-04	colored glow shadow	shadow-(indigo|purple|violet|blue|cyan|pink|fuchsia)-[0-9]|drop-shadow-\[[^]]*(#|rgb)
UI-05	blur orb or glass blob	blur-(2xl|3xl)|filter:[[:space:]]*blur\((4[0-9]|[5-9][0-9]|1[0-9]{2})px
UI-06	emoji in a heading, button, nav or list item	<(h[1-6]|button|nav|li)[^>]*>[^<]*(✨|⚡|🚀|🎉|🔥|💡|✅|📈|🎯|👋|⭐|💪|🙌)
UI-07	hype words	\b(supercharge|seamless(ly)?|revolutioni[sz]e|reimagine[d]?|world-class|next-gen|cutting-edge|game-chang[a-z]*|unleash|effortless(ly)?)\b
UI-08	filler copy	lorem ipsum|placeholder text|sample content|feature (one|two|three)\b|your (company|name) here
UI-09	placeholder assets	unsplash\.com|placehold\.co|picsum\.photos|via\.placeholder|placekitten	^[[:space:]]*(//|\*|/\*|\{/\*|<!--)|hostname:|remotePatterns|domains:
UI-10	dead link or handler	href="#"|onClick=\{\(\)[[:space:]]*=>[[:space:]]*\{[[:space:]]*\}\}
UI-11	focus outline removed with no visible replacement	outline-none|outline:[[:space:]]*(none\b|0(px|r?em)?([[:space:]]*([;,!}"'`]|$)|[[:space:]]+[a-z]))	focus(-visible|-within)?:((after|before):)?((ring|border|shadow|underline)([^-a-z0-9]|$)|(ring|border|shadow|bg)-([[($1-9a-mo-su-z]|n[^o]|no[^n]|non[^e]|t[^r]|tr[^a]|tra[^n])|outline-[1-9])
UI-12	transition-all	transition-all|transition:[[:space:]]*all\b
UI-13	animating layout properties	transition(-property)?:[^;]*\b(width|height|top|left|margin)\b|animate=\{\{[^}]*\b(width|height|top|left)\b
UI-14	idle decorative motion	animate-(bounce|ping)\b|animation[^;]*infinite|repeat:[[:space:]]*Infinity	skeleton|spinner|loader|loading|shimmer|progress|typing|caret|cursor([^-a-z]|$)|cursor-blink
UI-15	unverified social proof	trusted by[[:space:]]+[0-9,]+|[0-9]+k?\+[[:space:]]+(users|teams|customers|companies)|4\.[0-9][[:space:]]*(★|/5|stars)[^<]{0,40}(from|by|across|among)[[:space:]]+[0-9,.]+k?\+?[[:space:]]*(users|customers|teams|companies|clients|people|businesses)|join[[:space:]]+[0-9,]+\+?[[:space:]]
UI-16	generic action label	>[^<A-Za-z0-9]*(Submit|OK|Yes)[[:space:]]*<
UI-17	native alert/confirm/prompt	(^|[^.A-Za-z0-9_])(window\.)?(alert|confirm|prompt)\([[:space:]]*["'`]
UI-18	extra-heavy weight	font-(extrabold|black)\b|font-weight:[[:space:]]*(800|900)
UI-21	native title tooltip	<(button|a|span|div|img|td|th|label)[[:space:]]([^>]*[[:space:]])?title=
UI-22	icon and label say the same thing	<(Icon|Fi|fa)?(Plus|PlusCircle|Trash2?|Pencil|Edit|Download)(Icon)?\b[^<>]*/>[[:space:]]*(\{?["'`])?(Add|Agregar|Añadir|New|Nuevo|Nueva|Create|Crear|Delete|Eliminar|Borrar|Remove|Quitar|Edit|Editar|Download|Descargar)\b
UI-25	image without lazy loading	<img[[:space:]]	loading=|priority|fetchpriority
UI-26	hardcoded inline style	style=\{\{[^}]*(#[0-9a-f]{3,6}\b|rgb|[0-9]+px)|style="[^"]*(#[0-9a-f]{3,6}\b|rgb|[0-9]+px)|-\[#[0-9a-f]{3,8}\]	calc\(|env\(safe-area
UI-29	"how it works" step strip	>[^<]*(how it works|how to (order|buy|start)|in [0-9] (easy |simple )?steps|c[oó]mo (funciona|pedir|comprar|empezar)|en [0-9] (sencillos |simples )?pasos)[^<]*<	<a[[:space:]][^>]*href=
UI-30	horizontal scroll area	overflow-x-(auto|scroll)\b|overflow-x:[[:space:]]*(auto|scroll)	scrollbar-(none|hide)|no-scrollbar|scrollbar-width:[[:space:]]*none|tabindex=[{"']*0
UI-31	scroll box inside the page	overflow-(y-)?(auto|scroll)\b[^>]*(max-h-|\bh-\[|\bh-[0-9]+\b|<aside|sidebar)|(max-h-|\bh-\[|\bh-[0-9]+\b|<aside|sidebar)[^>]*overflow-(y-)?(auto|scroll)\b	role=["'](menu|listbox)|combobox|popover|dropdown|command|<pre|<code|<main[[:space:]>]
UI-32	default font an agent picks	(font-family|fontFamily|family=|@fontsource(-variable)?/|--font-[a-z-]*:)[^;{}]*\b(@FONTS@)\b|\b(@FONTS@)\b[^;]*(next/font/google|@fontsource|geist/font)|^[[:space:]]*(sans|serif|display|heading|body|mono)[[:space:]]*:[[:space:]]*\[[[:space:]]*["'](@FONTS@)\b
UI-34	sticky element that may never stick	(^|[^-a-z])sticky[^"'`]*[[:space:]]top-|(^|[^-a-z])top-[^"'`]*[[:space:]]sticky([^-a-z]|$)	self-(start|end|center|baseline)|align-self|<header|<nav|<thead|<th[[:space:]>]|(^|[^-a-z])(h|max-h)-(screen|dvh|svh|\[)
UI-35	ease-in on UI motion	(^|[^-a-z])ease-in([^-a-z]|$)|ease:[[:space:]]*["']easeIn["']
UI-36	entrance from scale(0)	scale\(0\)|(^|[^-a-z])scale-0([^-0-9.]|$)|scale:[[:space:]]*0([,}[:space:]]|$)
UI-37	100vh on a phone (h-screen)	100vh|(^|[^-a-z:]|max-[a-z]+:)(min-)?h-screen([^-a-z]|$)	dvh|svh|lvh|(^|[^-a-z])hidden[^"'`]*[[:space:]](sm|md|lg|xl):(block|flex|grid|inline)
UI-41	will-change left on	will-change:[[:space:]]*[a-z]|(^|[^-a-z:])will-change-(transform|opacity|scroll|contents|\[)	(hover|focus|focus-visible|active|group-hover|data-\[[^]]*\]):will-change|will-change:[[:space:]]*auto|animate-
UI-42	animating blur or backdrop-filter	transition(-property)?:[^;]*backdrop-filter|transition-\[[^]]*backdrop|transition-\[[^]]*filter[^]]*\][^"'`]*blur-|blur-[a-z0-9]+[^"'`]*transition-\[[^]]*filter|(animate|initial|exit|whileHover|whileInView|whileTap)=\{\{[^}]*(filter|backdropFilter):[[:space:]]*["'`][^"'`]*blur
UI-44	positive tabindex	tab-?index=["'{[:space:]]*[1-9]
UI-45	paste blocked on an input	onpaste=\{[^}]*preventDefault|onpaste=["'][^"']*(return false|preventDefault)|addEventListener\(["']paste["'].*preventDefault
RULES

_ui_under() { # $1 = subfolder with its slash, or empty: keeps the stdin paths under it
  # a plain prefix, not a pathspec: app/[id]/ is a folder, not a glob. With --since the whole repo
  # stays: a past report's ids outside the subfolder would read as fixed
  if [[ -z "$1" || -n "${since:-}" ]]; then cat; else UI_P="$1" awk 'index($0, ENVIRON["UI_P"]) == 1'; fi
}

_ui_ls() { # globs... -> files under the cwd: git's list, or a walk when the folder has no git (--no-git)
  if (( ${no_git:-0} )); then
    local -a names=(); local g
    for g in "$@"; do names+=(-o -name "$g"); done
    find . -type d \( -name node_modules -o -name .git \) -prune -o -type f \( "${names[@]:1}" \) -print | sed 's|^\./||' | sort
  else git -c core.quotePath=false ls-files -- "$@" 2>/dev/null; fi
}

_ui_files() { # [subfolder] UI sources, minus generated, vendored and test files
  # A subfolder limits the scan to it and adds its untracked files: a proposal under docs/designs/ is
  # reviewed before anyone commits it. public/ scripts are usually generated or vendored.
  local -a globs=('*.tsx' '*.jsx' '*.ts' '*.js' '*.vue' '*.svelte' '*.astro' '*.html' '*.css' '*.scss' '*.mdx')
  local data="$FK_DATA_DIRS|(^|/)__snapshots__/"
  (( ${fixtures:-0} )) && data='^$'
  { _ui_ls "${globs[@]}" | _ui_under "${1:-}"
    if [[ $# -gt 0 ]]; then
      git -c core.quotePath=false ls-files -o --exclude-standard -- "${globs[@]}" 2>/dev/null | UI_P="$1" awk 'index($0, ENVIRON["UI_P"]) == 1'
    fi; } \
    | grep -vE '(^|/)(node_modules|dist|build|out|\.next|vendor|coverage)/|(^|/)public/.*\.(m?js|cjs|ts)$|\.(test|spec|stories)\.|(^|/)(__tests__|tests?|e2e)/|\.min\.|\.d\.ts$' \
    | grep -vE "$data" | _ui_written || true
}

_ui_written() { # paths on stdin, minus what .gitattributes calls generated or vendored
  if (( ${no_git:-0} + ${fixtures:-0} > 0 )) || ! git grep -qE 'linguist-(generated|vendored)' -- '*.gitattributes' 2>/dev/null; then cat; return; fi
  git -c core.quotePath=false check-attr --stdin linguist-generated linguist-vendored \
    | awk -F': ' '{ f = $1; if (!(f in n)) { n[f] = 1; o[++k] = f } if ($3 == "set" || $3 == "true") bad[f] = 1 }
        END { for (i = 1; i <= k; i++) if (!(o[i] in bad)) print o[i] }'
}

_UI_BATCH="${FK_UI_BATCH:-2000}"
_ui_batch() { # cmd... :: files...; cmd per batch of files (exec hits ARG_MAX, a function call does not)
  local -a cmd=(); while [[ $# -gt 0 && "$1" != "::" ]]; do cmd+=("$1"); shift; done; shift
  local i=0 rc=1 r # worst rc wins: 2 error, then 0 hit, then 1 none
  while (( i < $# )); do
    r=0; "${cmd[@]}" "${@:i+1:_UI_BATCH}" || r=$?
    if (( r > 1 )); then rc=2; elif (( r == 0 && rc == 1 )); then rc=0; fi
    i=$((i + _UI_BATCH))
  done
  return "$rc"
}

_ui_tables() { # files with a table not hidden from assistive tech
  perl -0777 -ne 'next unless /<(table|tbody)[\s>]|<Table[\s>]/;
      my @t = /<[Tt]able\b([^>]*)>/g;
      print "$ARGV\n" unless @t && !grep { !/aria-hidden(\s*=\s*["\x27{]*true|\s|$)|role\s*=\s*["\x27](presentation|none)/ } @t' "$@"
}

# each_tag(text, cb): cb(start, tag) per tag; quote- and brace-aware, so style={{...}} and
# multi-line JSX tags come whole. Shared by _ui_tags and _ui_media.
# shellcheck disable=SC2016  # perl code, not shell
_UI_PL_TAGS='sub each_tag { my ($t, $cb) = @_; while ($t =~ /<[A-Za-z]/g) { my $s = pos($t) - 2; my ($d, $q, $i) = (0, "", $s + 1);
    for (; $i < length $t; $i++) { my $c = substr($t, $i, 1);
      if ($q) { if ($c eq "\\") { $i++ } elsif ($c eq $q) { $q = "" } } elsif ($c =~ /["\x27`]/) { $q = $c }
      elsif ($c eq "{") { $d++ } elsif ($c eq "}") { $d-- } elsif ($c eq ">" && !$d) { last } }
    $cb->($s, substr($t, $s, $i - $s + 1)) } }'

# Rows for both passes below: "file<TAB>line<TAB>id<TAB>label<TAB>basis<TAB>text"
_ui_media() { # UI-46 autoplay with sound, UI-47 disclosure trigger without aria-expanded
  perl -0777 -ne "$_UI_PL_TAGS"'
    next unless /autoplay|aria-controls/i; my $f = $_;
    each_tag($f, sub { my ($s, $tag) = @_; my ($n, $a) = $tag =~ /^<([A-Za-z][\w.]*)\b(.*)>$/s or return;
      my @hit;
      push @hit, "UI-46\tmedia that autoplays with sound\t$n autoplay"
        if $n =~ /^(video|audio)$/i && $a =~ /\bautoplay\b/i && ($n =~ /^audio$/i || $a !~ /\bmuted\b/i);
      if ($a =~ /\baria-controls\s*=/i && $a !~ /\baria-expanded\b/i && $a !~ /\brole\s*=\s*["\x27{]*\s*["\x27]?(tab|tabpanel|scrollbar)\b/i) {
        my ($c) = $a =~ /aria-controls\s*=\s*["\x27{]*([^"\x27}\s]*)/i; push @hit, "UI-47\tdisclosure trigger without aria-expanded\t$n $c" }
      return unless @hit; my $l = 1 + (substr($f, 0, $s) =~ tr/\n//); (my $one = $tag) =~ s/\s+/ /g;
      print "$ARGV\t$l\t$_\t$one\n" for @hit })' "$@"
}

_ui_raf_loops() { # UI-43 a function that schedules itself with no guard
  perl -0777 -ne 'next if /cancelAnimationFrame/ || !/requestAnimationFrame\(\s*[A-Za-z_\$]/; my $t = $_;
    while ($t =~ /requestAnimationFrame\(\s*([A-Za-z_\$][\w\$]*)\s*\)/g) { my ($n, $at) = ($1, $-[0]);
      my $ls = rindex($t, "\n", $at) + 1; my $line = substr($t, $ls, index($t . "\n", "\n", $at) - $ls);
      next if $line =~ /\bif\s*\(|&&|\?|\breturn\b/;
      my $def = 0; while (/(?:function\s+\Q$n\E\b[^{]*|\b\Q$n\E\s*=\s*(?:async\s*)?(?:function\b[^{]*|\([^)]*\)\s*=>\s*|\w+\s*=>\s*))\{/g) {
        my ($s, $d, $i) = ($+[0], 1, $+[0]); for (; $i < length $_ && $d; $i++) { my $c = substr($_, $i, 1); $d++ if $c eq "{"; $d-- if $c eq "}" }
        $def = 1 if $at > $s && $at < $i }
      next unless $def; (my $one = $line) =~ s/^\s+//; my $l = 1 + (substr($t, 0, $at) =~ tr/\n//);
      print "$ARGV\t$l\tUI-43\tframe loop with no cancelAnimationFrame\trequestAnimationFrame($n)\t$one\n" }' "$@"
}

_ui_bans() { # $1 DESIGN.md -> rows shaped like _UI_RULES (UI-40), one per `ban:` / `ban-text:` under ### Stop using
  awk '/^#+[[:space:]]/ { on = ($0 ~ /^###[[:space:]]+Stop using/); next }
    on { s = $0
      while (match(s, /`ban(-text)?:[^`]+`/)) {
        r = substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH)
        k = r; sub(/:.*/, "", k); sub(/^[^:]*:[[:space:]]*/, "", r); sub(/[[:space:]]+$/, "", r)
        if (r == "") continue
        e = r; if (k == "ban-text") gsub(/[][\\.*^$(){}?+|]/, "\\\\&", e)
        print "UI-40\tDESIGN.md Stop using (" k ": " r ")\t" e "\t"
      } }' "$1"
}

_ui_fonts() { # $1 DESIGN.md or "" -> _UI_FONTS minus the faces its frontmatter declares
  # awk, not design-health's YAML reader: ui-scan runs without python. _UI_FONTS keeps no | inside groups
  awk -v all="$_UI_FONTS" 'NR == 1 && !/^---/ { exit } NR > 1 && /^---/ { exit }
    /fontFamily/ { s = $0; sub(/.*fontFamily[^:]*:/, "", s); n = split(s, p, /[],"\047[{}]/)
      for (i = 1; i <= n; i++) { f = tolower(p[i]); gsub(/[^a-z]/, "", f); if (f != "") d[f] = 1 } }
    END { n = split(all, a, "|"); out = ""
      for (i = 1; i <= n; i++) { c = tolower(a[i]); sub(/[(].*/, "", c); gsub(/[^a-z]/, "", c)
        if ((c in d) || ((c "sans") in d) || ((c "mono") in d)) continue
        out = out (out == "" ? "" : "|") a[i] }
      print (out == "" ? "@none@" : out) }' "${1:-/dev/null}"
}

_ui_tags() { # files -> "file:line<TAB>tag" for each overflow or outline line of a tag Prettier split over lines
  perl -0777 -ne "$_UI_PL_TAGS"' my $f = $_;
    each_tag($f, sub { my ($s, $tag) = @_; return unless $tag =~ /\n/ && $tag =~ /overflow|outline-none/i;
      my $l = 1 + (substr($f, 0, $s) =~ tr/\n//); (my $one = $tag) =~ s/\s+/ /g;
      for (split /\n/, $tag) { print "$ARGV:$l\t$one\n" if /overflow|outline-none/i; $l++ } })' "$@"
}

_ui_hash() { local h; read -r h _ < <(cksum <<<"${1//[[:space:]]/}"); printf '%06x' $((h % 16777216)); }

# Old report rows (| id | severity | where | ...) against this run's marks. A UI- id gone from
# this run but with the same rule in the same file is likely renamed (the id scheme can change
# between versions); an id the report already lists is never a rename target. R-, J- and DG-
# ids need the rendered or judgment pass.
_ui_since() { # $1 report, $2 "fid<TAB>file<TAB>open|ignored" lines, [$3 id prefix, $4 hand-checked ids, $5 ignore file]
  echo "-- since $1"
  UI_MARKS="$2" P="${3:-UI}" H="${4:-R-|J-|DG-}" IGN="${5:-.ui-review/ignore.md}" awk -F'|' '
    BEGIN {
      n = split(ENVIRON["UI_MARKS"], m, "\n")
      for (i = 1; i <= n; i++) {
        if (m[i] == "") continue
        split(m[i], p, "\t"); st[p[1]] = p[3]; fl[p[1]] = p[2]
        if (p[3] == "open") cur[++nc] = p[1]
      }
    }
    /^[[:space:]]*\|/ {
      id = $2; w = $4; gsub(/[`[:space:]]/, "", id); gsub(/`/, "", w)
      sub(/^[[:space:]]+/, "", w); sub(/[[:space:]].*$/, "", w); sub(/:[0-9]+(-[0-9]+)?$/, "", w)
      if (id ~ ("^(" ENVIRON["P"] "-[0-9][0-9]-[0-9a-f]+|" ENVIRON["H"] ")")) { rid[++nr] = id; rw[nr] = w; old[id] = 1 }
    }
    END {
      for (i = 1; i <= nr; i++) {
        id = rid[i]; w = rw[i]; at = (w != "" ? " (" w ")" : "")
        if (id !~ ("^" ENVIRON["P"] "-")) { print "  check by hand  " id at; nh++; continue }
        if (st[id] == "open") { print "  still open     " id; no++; continue }
        if (st[id] == "ignored") { print "  accepted       " id " (listed in " ENVIRON["IGN"] ")"; continue }
        rule = id; sub(/-[^-]*$/, "-", rule); alt = ""
        for (j = 1; w != "" && j <= nc; j++) {
          c = cur[j]
          if (index(c, rule) == 1 && fl[c] == w && !(c in old) && !(c in taken)) { alt = alt (alt == "" ? "" : " ") c; taken[c] = 1 }
        }
        if (alt != "") { print "  renamed?       " id " -> " alt " (same rule, same file: read the line to confirm)"; no++; continue }
        print "  fixed          " id at; nf++
      }
      for (j = 1; j <= nc; j++) { c = cur[j]; if (!(c in old) && !(c in taken)) { print "  new            " c " (" fl[c] ")"; nn++ } }
      printf "   since: %d fixed, %d still open, %d new, %d to check by hand\n", nf, no, nn, nh
    }' "$1"
}

# Shared by ui-scan and ios-scan. Both set the caller's locals (bash dynamic scope):
# _scan_args fills since, root and prefix and cd's to root; _scan_emit reads fmt, ign and since
# and updates keys, seen, ignored, marks, hits and cats.
_scan_since() { # $1 tool: makes $since absolute and checks the report exists
  [[ -z "$since" ]] && return 0
  [[ "$since" == /* ]] || since="$PWD/$since"
  [[ -f "$since" ]] || { echo "x $1: --since report not found: $since" >&2; return 2; }
}

# Resets the state _scan_emit reads and updates; the caller declares it local:
# ignore ign ignored hits cats seen keys marks fmt
_scan_init() { # $1 ignore file, $2 printf format of a finding line
  ignore="$1"; fmt="$2"; ign=""; ignored=0; hits=0; cats=" "; seen=$'\n'; keys=$'\n'; marks=""
  if [[ -f "$ignore" ]]; then ign="$(cat "$ignore")"; fi
}

_scan_args() { # $1 tool, then its args: [--since <report.md>] [path]; ui-scan also --no-git, --fixtures
  local tool="$1" target="." explicit=0 usage="[--since <report.md>] [path]"; shift
  [[ "$tool" == ui-scan ]] && usage="[--since <report.md>] [--no-git] [--fixtures] [path]"
  while [[ $# -gt 0 ]]; do
    case "$tool $1" in
      "$tool --since") _need_val "$tool" "$@" || return 2; since="$2"; shift 2 ;;
      "ui-scan --no-git") no_git=1; shift ;;
      "ui-scan --fixtures") fixtures=1; shift ;;
      "$tool -"?*) echo "x $tool: unknown flag: $1 (usage: flowkit $tool $usage)" >&2; return 2 ;;
      *) target="$1"; explicit=1; shift ;;
    esac
  done
  _scan_since "$tool" || return 2
  if (( ${no_git:-0} )); then
    root="$(cd "$target" 2>/dev/null && pwd)" || { echo "x $tool: not a directory: $target" >&2; return 2; }
    cd "$root" || return 2; return 0
  fi
  root="$(git -C "$target" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x $tool: not a git repo: $target$([[ "$tool" == ui-scan ]] && echo " (a folder with no git: --no-git)")" >&2; return 2; }
  (( explicit )) && prefix="$(git -C "$target" rev-parse --show-prefix 2>/dev/null)"
  cd "$root" || return 2
}

# The id hashes what matched, not the whole line, so editing the rest of the line keeps it;
# a repeat of the same match in the same file gets its ordinal.
# An app-wide finding shows its first hit but sets _scan_idf="(project)" for the call, so a new
# file that sorts first keeps the id
_scan_emit() { # $1 rule, $2 file, $3 line, $4 label, $5 text shown, $6 id basis (default $5)
  local basis="${6:-$5}" k=1 fid key idf="${_scan_idf:-$2}"
  basis="${basis//[[:space:]]/}"; key="$1|$idf|$basis"
  while [[ "$keys" == *$'\n'"$key#$k"$'\n'* ]]; do k=$((k + 1)); done
  keys+="$key#$k"$'\n'
  if (( k == 1 )); then fid="$1-$(_ui_hash "$idf|$basis")"; else fid="$1-$(_ui_hash "$idf|$basis|$k")"; fi
  [[ "$seen" == *$'\n'"$fid"$'\n'* ]] && return 0; seen+="$fid"$'\n'
  if [[ -n "$ign" && "$ign" == *"$fid"* ]]; then
    ignored=$((ignored + 1))
    if [[ -n "$since" ]]; then marks+="$fid"$'\t'"$2"$'\tignored\n'; fi
    return 0
  fi
  if [[ -n "$since" ]]; then marks+="$fid"$'\t'"$2"$'\topen\n'; fi
  local t="${5#"${5%%[![:space:]]*}"}"
  # shellcheck disable=SC2059  # fmt is the caller's fixed column layout
  printf "$fmt" "$fid" "$2${3:+:$3}" "$4" "${t:0:90}"
  hits=$((hits + 1)); [[ "$cats" == *" $1 "* ]] || cats+="$1 "
}

run_ui_scan() { # [--since <report.md>] [--no-git] [--fixtures] [path]
  local since="" root="" prefix="" no_git=0 fixtures=0
  _scan_args ui-scan "$@" || return 2
  local -a files=() pre=()
  local f
  [[ -n "$prefix" ]] && pre=("$prefix") # a subfolder, not the root: the root stays tracked-only
  while IFS= read -r f; do [[ -f "$f" ]] && files+=("$f"); done < <(_ui_files ${pre[@]+"${pre[@]}"})
  if [[ ${#files[@]} -eq 0 ]]; then echo "-- ui-scan: no $( (( no_git )) || echo "tracked ")UI source files"; return 2; fi
  echo "-- ui-scan ($root, ${#files[@]} files)"

  local desktop n native=""; desktop="$(_ui_desktop || true)"
  [[ -n "$desktop" ]] && echo "   desktop app: $(paste -sd, - <<<"$desktop" | sed 's/,/, /g')"

  local ignore ign ignored hits cats seen keys marks fmt # marks: fid<TAB>file<TAB>open|ignored, for --since
  _scan_init .ui-review/ignore.md '  %-14s %-40s %s | %s\n'
  local id label re unless ln text out grc broke="" bans="" tags="" tag shown
  # UI-40: a Stop using line the owner wrote as a rule fails every later screen that repeats it
  # UI-32: a face DESIGN.md declares is the project's choice, not a default
  local design="" rules
  [[ -f DESIGN.md ]] && { design=DESIGN.md; bans="$(_ui_bans DESIGN.md)"; }
  rules="${_UI_RULES//@FONTS@/$(_ui_fonts "$design")}"
  # UI-25 also flags an image with no aspect ratio or size: the layout jumps when it loads.
  # next/image and astro:assets render <Image>, which sizes itself and never matches <img.
  local sized='aspect-|(^|[^-a-z])(width|height)=|(^|[^-a-z])(size|inset)-[0-9[]|(^|[^-a-z])h-[0-9[][^>]*(^|[^-a-z])w-([0-9[]|full)|(^|[^-a-z])w-([0-9[]|full)[^>]*(^|[^-a-z])h-[0-9[]'
  # a dialog, sheet or drawer body scrolls under a fixed header and footer: the accessible pattern at 320px and 200% zoom
  local dialogs
  dialogs=$'\n'"$(_ui_batch grep -lEi 'role=["'\'']dialog|aria-modal|<(dialog|sheet|drawer|modal)(content|body)?[[:space:]>]' :: "${files[@]}" 2>/dev/null || true)"$'\n'
  local styled scrollers actions
  styled=$'\n'"$(_ui_batch _ui_css_focus :: "${files[@]}" 2>/dev/null || true)"$'\n'
  scrollers=$'\n'"$(_ui_css_scrollers "${files[@]}" 2>/dev/null || true)"$'\n'
  actions=$'\n'"$(_ui_batch _ui_actions :: "${files[@]}" 2>/dev/null || true)"$'\n'
  shopt -s nocasematch
  while IFS=$'\t' read -r id label re unless; do
    [[ -z "$id" ]] && continue
    grc=0; out="$(_ui_batch grep -nEiH -- "$re" :: "${files[@]}")" || grc=$?
    (( grc > 1 )) && { broke+=" $id"; continue; }
    while IFS=: read -r f ln text; do
      [[ -z "$f" ]] && continue
      if [[ "$id" == UI-25 && ! "$text" =~ $sized ]]; then
        _scan_emit UI-25 "$f" "$ln" "image without reserved space (layout shift)" "$text" \
          "size|$(grep -oEi -m1 '<img[[:space:]][^>]*' <<<"$text" | head -1)"
      fi
      [[ -n "$unless" && "$text" =~ $unless ]] && continue
      shown="$label"
      case "$id" in
        UI-09) [[ "$f" =~ \.config\.[cm]?[jt]s$ ]] && continue ;;
        UI-11) [[ "$styled" == *$'\n'"$f:$ln"$'\n'* ]] && continue
               # a heading or a region focused from code after a route change needs no ring
               [[ "$text" =~ tabindex=[\{\"\']*-1 && "$text" =~ \<(h[1-6]|main|section|p|div)[[:space:]] && ! "$text" =~ role= ]] && continue ;;
        UI-16) [[ "$actions" == *$'\n'"$f:$ln"$'\n'* ]] || continue ;;
        UI-30) [[ "$scrollers" == *$'\n'"$f:$ln"$'\tok\n'* ]] && continue
               [[ "$scrollers" == *$'\n'"$f:$ln"$'\tunknown\n'* ]] && shown="$label (not confirmed: no element found with its class)" ;;
        UI-37) [[ -n "$desktop" ]] && grep -qxF -- "$(_ui_package "$f")" <<<"$desktop" && { native+="$f:$ln"$'\n'; continue; }
               [[ "$text" =~ min-h(eight)?[-:] && ! "$text" =~ (^|[^-a-z])(h-screen|height:) ]] && shown="100vh minimum on a phone (min-h-screen)" ;;
      esac
      if [[ "$id" == UI-3[01] || "$id" == UI-11 ]]; then # the exception may sit on another line of the same tag
        [[ -n "$tags" ]] || tags=$'\n'"$(_ui_batch _ui_tags :: "${files[@]}" 2>/dev/null || true)"$'\n'
        if [[ "$tags" == *$'\n'"$f:$ln"$'\t'* ]]; then
          tag="${tags#*$'\n'"$f:$ln"$'\t'}"; [[ "${tag%%$'\n'*}" =~ $unless ]] && continue
        fi
      fi
      [[ "$id" == UI-3[01] && "$dialogs" == *$'\n'"$f"$'\n'* ]] && continue
      _scan_emit "$id" "$f" "$ln" "$shown" "$text" "$(grep -oEi -m1 -- "$re" <<<"$text" | head -1)"
    done <<<"$out"
  done <<<"$rules"$'\n'"$bans"
  # the same files can also be a website, and nothing in the repo says so for sure: the lines are named, not dropped
  if [[ -n "$native" ]]; then
    n="$(grep -c . <<<"$native" || true)"
    echo "   UI-37 left out of $n line(s) of the desktop app; they count if it is also served as a website: $(grep . <<<"$native" | head -8 | paste -sd' ' -)$( (( n > 8 )) && echo " and $((n - 8)) more")"
  fi

  # UI-15, bare rating: a product card's rating is data, so only marketing files count, and
  # not where the line renders ratings from data. Lines with the "from N users" claim are done.
  local mkt='hero|landing|testimonial|home|^(src/)?(pages/index|app/page)\.' rating='4\.[0-9][[:space:]]*(★|/5|stars)|★★★★★'
  local tmpl='\.map\(|\{[^}]*(rating|stars|score)'
  local proof; proof="$(awk -F'\t' '$1 == "UI-15" { print $3 }' <<<"$_UI_RULES")"
  local -a mfiles=()
  for f in "${files[@]}"; do [[ "$f" =~ $mkt ]] && mfiles+=("$f"); done
  if (( ${#mfiles[@]} > 0 )); then
    while IFS=: read -r f ln text; do
      [[ -z "$f" || "$text" =~ $proof || "$text" =~ $tmpl ]] && continue
      _scan_emit UI-15 "$f" "$ln" "unverified social proof" "$text" "$(grep -oEi -m1 -- "$rating" <<<"$text" | head -1)"
    done < <(_ui_batch grep -nEiH -- "$rating" :: "${mfiles[@]}" 2>/dev/null || true)
  fi
  shopt -u nocasematch

  # UI-33: in one class string, base padding below a large radius (rounded-2xl and up, or an
  # arbitrary px/rem value); images, avatars, chips and pills keep small padding on purpose.
  # shellcheck disable=SC2016  # perl code, not shell
  local basis pad_pl='
    while (/(["\x27`])((?:(?!\1).)*?\brounded-(?:[234]xl|\[[0-9.]+(?:px|rem)\])(?:(?!\1).)*)\1/g) {
      my $c = $2; my ($tag) = substr($_, 0, $-[0]) =~ /<([A-Za-z][\w.]*)[^<]*$/;
      next if $c =~ /(^|\s)rounded-full(\s|$)|avatar|chip|badge|pill/i || ($tag // "") =~ /^(img|Image|Avatar|Badge|Chip)$/i;
      my ($rad, %pad, @hit);
      for my $t (split /\s+/, $c) {
        if ($t =~ /^rounded-([234])xl$/) { $rad = {2 => 16, 3 => 24, 4 => 32}->{$1}; push @hit, $t }
        elsif ($t =~ /^rounded-\[([0-9.]+)(px|rem)\]$/) { $rad = $2 eq "rem" ? $1 * 16 : $1; push @hit, $t }
        elsif ($t =~ /^(p|px|py)-(?:([0-9.]+)|(px)|\[([0-9.]+)(px|rem)\])$/) {
          $pad{$1} = defined $2 ? $2 * 4 : defined $3 ? 1 : $5 eq "rem" ? $4 * 16 : $4; push @hit, $t }
      }
      my @p = grep { defined } ($pad{px} // $pad{p}, $pad{py} // $pad{p});
      next unless defined $rad && @p;
      my ($min) = sort { $a <=> $b } @p;
      print "$ARGV\t$.\t@hit\t$_" if $min < $rad;
    }
  } continue { close ARGV if eof'
  local -a rfiles=()
  while IFS= read -r f; do rfiles+=("$f"); done < <(_ui_batch grep -lE 'rounded-([234]xl|\[)' :: "${files[@]}" 2>/dev/null || true)
  if (( ${#rfiles[@]} > 0 )); then
    while IFS=$'\t' read -r f ln basis text; do
      [[ -z "$f" ]] && continue
      _scan_emit UI-33 "$f" "$ln" "padding smaller than the corner radius" "$text" "$basis"
    done < <(_ui_batch perl -ne "$pad_pl" :: "${rfiles[@]}" 2>/dev/null || true)
  fi

  # UI-43: a function that schedules itself with requestAnimationFrame, unguarded, in a file with
  # no cancelAnimationFrame keeps painting after the component is gone; a one-shot call is fine.
  # UI-46, UI-47 and UI-54 read the whole file, so what is split over lines still counts
  local pid plab
  while IFS=$'\t' read -r f ln pid plab basis text; do
    [[ -z "$f" ]] && continue
    _scan_emit "$pid" "$f" "$ln" "$plab" "$text" "$basis"
  done < <({ _ui_batch _ui_raf_loops :: "${files[@]}"; _ui_batch _ui_media :: "${files[@]}"; _ui_batch _ui_source_a11y :: "${files[@]}"; _ui_batch _ui_markup :: "${files[@]}"
    command -v python3 >/dev/null 2>&1 && printf '%s\n' "${files[@]}" | grep -E '\.(css|scss)$' | tr '\n' '\0' \
      | xargs -0 python3 -I "$SCRIPT_DIR/lib/ui_tokens.py"; } 2>/dev/null || true)

  local radii
  radii="$( { _ui_batch grep -ohE '\brounded-(sm|md|lg|xl|2xl|3xl|\[[^]]+\])' :: "${files[@]}" 2>/dev/null || true; } | sort -u | wc -l | tr -d ' ')"
  (( radii > 4 )) && _scan_emit UI-19 "(project)" "" "more than 4 radii" "$radii distinct rounded-* values (a system holds at most 4, one per role)" radii
  if grep -qE '"(framer-motion|motion)"[[:space:]]*:' package.json 2>/dev/null \
     && [[ -z "$(_ui_batch grep -lE 'reducedMotion=|useReducedMotion' :: "${files[@]}" 2>/dev/null)" ]]; then
    _scan_emit UI-20 package.json "" "motion without reduced-motion config" "no <MotionConfig reducedMotion=\"user\"> (its default ignores the OS setting)"
  elif [[ -z "$(_ui_batch grep -lE 'prefers-reduced-motion|motion-reduce:|motion-safe:|useReducedMotion|reducedMotion=' :: "${files[@]}" 2>/dev/null)" ]]; then
    local anim loaders uses="" what="no prefers-reduced-motion block or motion-safe/motion-reduce anywhere (a candidate: confirm in the browser)"
    anim="$( { _ui_batch grep -lE '@keyframes' :: "${files[@]}" || grep -lE '"(gsap|lottie-web|lottie-react|@lottiefiles/[a-z-]+)"[[:space:]]*:' package.json || true; } 2>/dev/null | head -1)"
    if [[ -z "$anim" ]]; then # Tailwind's utilities bring the motion with no @keyframes; a loader alone is fine, as in UI-14
      loaders="$(awk -F'\t' '$1 == "UI-14" { print $4 }' <<<"$_UI_RULES")"
      uses="$( { _ui_batch grep -noHE '.*(^|[^-a-z])animate-(spin|pulse|bounce|ping|\[).*' :: "${files[@]}" 2>/dev/null || true; } \
        | grep -viE "^[^:]*:[0-9]*:.*($loaders)" | grep -oE '^[^:]*:|[^-a-z]animate-(spin|pulse|bounce|ping|\[)' || true)"
      anim="$(head -1 <<<"$uses")"; anim="${anim%:}"
      uses="$(grep -c 'animate-' <<<"$uses" || true) animate-* use(s), "
    fi
    [[ -n "$anim" ]] && _scan_idf="(project)" _scan_emit UI-20 "$anim" "" "animation without a reduced-motion guard" "$uses$what" "$what"
  fi

  local -a bare=()
  if grep -qE '"next"[[:space:]]*:' ./package.json ./*/package.json ./*/*/package.json 2>/dev/null; then
    while IFS= read -r f; do bare+=("$f"); done < <(_ui_untitled_routes "${files[@]}")
  fi
  if (( ${#bare[@]} > 0 )); then
    _scan_idf="(project)" _scan_emit UI-49 "${bare[0]}" "" "route with no title of its own" \
      "${#bare[@]} route(s) share the root layout's title: ${bare[*]#*app/}" untitled-routes
  fi

  local -a zeb=() emp=() cand=()
  local tag='<(table|tbody)[[:space:]>]' lower kit fed prim
  # Data tables by behavior: rows come from data (.map or items/rows/data=) or a HeroUI/NextUI
  # <Table> (zebra and empty state are its props). The file that defines Table owns zebra; the
  # one that feeds it owns the empty state. A static <table> is layout.
  # A file whose every table is hidden from assistive tech (aria-hidden, role=presentation)
  # holds pictures of tables. One perl pass reads whole files, so tags may span lines.
  while IFS= read -r f; do cand+=("$f"); done < <(_ui_batch _ui_tables :: "${files[@]}" 2>/dev/null || true)
  if (( ${#cand[@]} > 0 )); then
    lower=$'\n'"$(_ui_batch grep -lE "$tag" :: "${cand[@]}" 2>/dev/null || true)"$'\n'
    kit=$'\n'"$(_ui_batch grep -lE '@(heroui|nextui-org)/' :: "${cand[@]}" 2>/dev/null || true)"$'\n'
    fed=$'\n'"$(_ui_batch grep -lE '\.map\(|[[:space:]](items|rows|data)=\{' :: "${cand[@]}" 2>/dev/null || true)"$'\n'
    prim=$'\n'"$(_ui_batch grep -lE '(function|const) Table([^A-Za-z0-9_]|$)' :: "${cand[@]}" 2>/dev/null || true)"$'\n'
    for f in "${cand[@]}"; do
      if [[ "$kit" == *$'\n'"$f"$'\n'* ]] || [[ "$lower" == *$'\n'"$f"$'\n'* && "$fed" == *$'\n'"$f"$'\n'* ]]; then
        zeb+=("$f"); emp+=("$f")
      elif [[ "$lower" == *$'\n'"$f"$'\n'* && "$prim" == *$'\n'"$f"$'\n'* ]]; then zeb+=("$f")
      elif [[ "$fed" == *$'\n'"$f"$'\n'* ]]; then emp+=("$f"); fi
    done
  fi
  if (( ${#zeb[@]} > 0 )); then
    while IFS= read -r f; do _scan_emit UI-23 "$f" "" "table without zebra rows" "rows share one background; alternate them (even:bg-*)"
    done < <(_ui_batch grep -LiE 'even:|odd:|nth-child\((even|odd)|striped|zebra' :: "${zeb[@]}" 2>/dev/null || true)
  fi
  if (( ${#emp[@]} > 0 )); then
    local empty_re='EmptyState|emptyContent|\.length[[:space:]]*(===?|<=?)[[:space:]]*[01]|!\w+\??\.length|no results|sin resultados|no hay|nothing (here|found)'
    local stem users
    local -a with_empty=()
    while IFS= read -r u; do with_empty+=("$u"); done < <(_ui_batch grep -liE "$empty_re" :: "${files[@]}" 2>/dev/null || true)
    # the empty state often lives in the parent that imports this file (matched by import path)
    while IFS= read -r f; do
      stem="${f##*/}"; stem="${stem%%.*}"
      [[ "$stem" == index ]] && { stem="${f%/*}"; stem="${stem##*/}"; }
      users=""
      (( ${#with_empty[@]} > 0 )) && users="$( { _ui_batch grep -lE "from[[:space:]]*['\"][^'\"]*/$stem(/index)?(\.[jt]sx?)?['\"]" \
        :: "${with_empty[@]}" 2>/dev/null || true; } | grep -vxF "$f" || true)"
      [[ -n "$users" ]] && continue
      _scan_emit UI-24 "$f" "" "table without an empty state" "no branch for zero rows or zero results, here or in the parent that renders it"
    done < <(_ui_batch grep -LiE "$empty_re" :: "${emp[@]}" 2>/dev/null || true)
  fi

  local -a grids=()
  while IFS= read -r f; do grids+=("$f"); done < <(_ui_batch grep -lE 'grid-cols-[34]\b|repeat\((3|4|auto-fit|auto-fill)' :: "${files[@]}" 2>/dev/null || true)
  if (( ${#grids[@]} > 0 )); then
    # a colored tint only: gray/slate placeholders are avatars, not icon tiles
    local n='[^"'"'"'`]*' r='rounded-(full|xl|2xl|lg)' sz='\b(size|[hw])-(8|9|10|11|12|14|16)\b'
    local bg='bg-(red|orange|amber|yellow|lime|green|emerald|teal|cyan|sky|blue|indigo|violet|purple|fuchsia|pink|rose)-(50|100)'
    # the tint can also come from data: `${f.bg}` over items holding "bg-blue-100"
    local ip='\$\{[^}]*\}'
    local tile="($r$n$bg|$bg$n$r)" dyn="($r$n$ip|$ip$n$r)"
    while IFS= read -r f; do
      _scan_emit UI-28 "$f" "" "icon tile card grid" "tinted icon tile + title + description repeated in a grid; see the Cards note in signs.md"
    done < <({ _ui_batch grep -lE "$tile$n$sz|$sz$n$tile" :: "${grids[@]}"
               _ui_batch grep -lE "$dyn$n$sz|$sz$n$dyn" :: "${grids[@]}" | while IFS= read -r g; do grep -lE "$bg" "$g"; done
             } 2>/dev/null | sort -u || true)
  fi

  local big
  while IFS= read -r f; do
    [[ -f "$f" ]] || continue
    big="$(wc -c < "$f" | tr -d ' ')"
    (( big > 512000 )) && _scan_emit UI-27 "$f" "" "heavy image" "$((big / 1024)) KB (over 500 KB; resize, compress or serve webp/avif)" heavy-image
  done < <(_ui_ls '*.png' '*.jpg' '*.jpeg' '*.gif' '*.webp' '*.avif' | _ui_under "$prefix")

  if [[ -f DESIGN.md ]]; then
    local nban=0; [[ -n "$bans" ]] && nban="$(grep -c . <<<"$bans")"
    echo "   DESIGN.md: present, $nban Stop using rule(s) checked (UI-40); the skill applies the other lines and Preferences"
  else
    echo "   DESIGN.md: none (generic rules only; the design-guide skill writes one)"
  fi
  (( ignored > 0 )) && echo "   ignored: $ignored finding(s) listed in $ignore"
  [[ -n "$since" ]] && _ui_since "$since" "$marks"
  if [[ -n "$broke" ]]; then
    echo "x ui-scan: not run for rule(s)$broke (grep failed, see above); $hits candidate(s) from the rest"
    return 2
  fi
  if (( hits == 0 )); then echo "ok ui-scan: no candidates"; return 0; fi
  local ncat; ncat="$(wc -w <<<"$cats" | tr -d ' ')"
  echo "x ui-scan: $hits candidate(s) in $ncat rule(s); confirm each before reporting"
  return 1
}
