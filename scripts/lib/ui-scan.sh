# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# ui-scan: layer 1 of ui-review. Greps tracked UI source for signs a screen was generated on
# defaults, each with a stable rule id and a finding id that survives line moves (rule + file +
# hash of the matched line). Ids listed in .ui-review/ignore.md are dropped and counted.
# Every hit is a candidate for the skill to confirm, never a verdict. Exit 0 none, 1 hits, 2 not run.
# --since <report> also matches a saved ui-review report's ids against this run (fixed/open/new).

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
UI-09	placeholder assets	unsplash\.com|placehold\.co|picsum\.photos|via\.placeholder|placekitten
UI-10	dead link or handler	href="#"|onClick=\{\(\)[[:space:]]*=>[[:space:]]*\{[[:space:]]*\}\}
UI-11	focus outline removed with no visible replacement	outline-none|outline:[[:space:]]*(none|0)\b	focus(-visible|-within)?:(ring|border|outline-[1-9]|shadow|bg-)|:focus
UI-12	transition-all	transition-all|transition:[[:space:]]*all\b
UI-13	animating layout properties	transition(-property)?:[^;]*\b(width|height|top|left|margin)\b|animate=\{\{[^}]*\b(width|height|top|left)\b
UI-14	idle decorative motion	animate-(bounce|ping)\b|animation[^;]*infinite|repeat:[[:space:]]*Infinity	skeleton|spinner|loader|loading|shimmer|progress|typing|caret|cursor
UI-15	unverified social proof	trusted by[[:space:]]+[0-9,]+|[0-9]+k?\+[[:space:]]+(users|teams|customers|companies)|4\.[0-9][[:space:]]*(★|/5|stars)|join[[:space:]]+[0-9,]+\+?[[:space:]]
UI-16	generic action label	>[^<A-Za-z0-9]*(Submit|OK|Continue|Yes|Confirm)[[:space:]]*<
UI-17	native alert/confirm/prompt	(^|[^.A-Za-z0-9_])(window\.)?(alert|confirm|prompt)\([[:space:]]*["'`]
UI-18	extra-heavy weight	font-(extrabold|black)\b|font-weight:[[:space:]]*(800|900)
UI-21	native title tooltip	<(button|a|span|div|img|td|th|label)[[:space:]]([^>]*[[:space:]])?title=
UI-22	icon and label say the same thing	<(Icon|Fi|fa)?(Plus|PlusCircle|Trash2?|Pencil|Edit|Download)(Icon)?\b[^<>]*/>[[:space:]]*(\{?["'`])?(Add|Agregar|Añadir|New|Nuevo|Nueva|Create|Crear|Delete|Eliminar|Borrar|Remove|Quitar|Edit|Editar|Download|Descargar)\b
UI-25	image without lazy loading	<img[[:space:]]	loading=|priority|fetchpriority
UI-26	hardcoded inline style	style=\{\{[^}]*(#[0-9a-f]{3,6}\b|rgb|[0-9]+px)|style="[^"]*(#[0-9a-f]{3,6}\b|rgb|[0-9]+px)|-\[(#[0-9a-f]{3,6}|[0-9]+px)\]	calc\([^)]*[0-9](d|s|l)?v[hw]|env\(safe-area
UI-29	"how it works" step strip	>[^<]*(how it works|how to (order|buy|start)|in [0-9] (easy |simple )?steps|c[oó]mo (funciona|pedir|comprar|empezar)|en [0-9] (sencillos |simples )?pasos)[^<]*<	<a[[:space:]][^>]*href=
UI-30	horizontal scroll area	overflow-x-(auto|scroll)\b|overflow-x:[[:space:]]*(auto|scroll)	scrollbar-(none|hide)|no-scrollbar|scrollbar-width:[[:space:]]*none
UI-31	scroll box inside the page	overflow-(y-)?(auto|scroll)\b[^>]*(max-h-|\bh-\[|\bh-[0-9]+\b|<aside|sidebar)|(max-h-|\bh-\[|\bh-[0-9]+\b|<aside|sidebar)[^>]*overflow-(y-)?(auto|scroll)\b	role=["'](menu|listbox)|combobox|popover|dropdown|command|<pre|<code|<main[[:space:]>]
UI-32	default font an agent picks	(font-family|fontFamily|family=|@fontsource(-variable)?/|--font-[a-z-]*:)[^;{}]*\b(Inter|Geist(Sans|Mono)?|Space[ _+-]?Grotesk|Instrument[ _+-]?Serif|Plus[ _+-]?Jakarta[ _+-]?Sans|Fraunces|Poppins|Manrope|Outfit|Montserrat|Roboto|Open[ _+-]?Sans|Satoshi|General[ _+-]?Sans|Clash[ _+-]?Display|Cabinet[ _+-]?Grotesk|Lato|Raleway|Nunito|Figtree)\b|\b(Inter|Geist(Sans|Mono)?|Space[ _+-]?Grotesk|Instrument[ _+-]?Serif|Plus[ _+-]?Jakarta[ _+-]?Sans|Fraunces|Poppins|Manrope|Outfit|Montserrat|Roboto|Open[ _+-]?Sans|Satoshi|General[ _+-]?Sans|Clash[ _+-]?Display|Cabinet[ _+-]?Grotesk|Lato|Raleway|Nunito|Figtree)\b[^;]*(next/font/google|@fontsource|geist/font)|^[[:space:]]*(sans|serif|display|heading|body|mono)[[:space:]]*:[[:space:]]*\[[[:space:]]*["'](Inter|Geist(Sans|Mono)?|Space[ _+-]?Grotesk|Instrument[ _+-]?Serif|Plus[ _+-]?Jakarta[ _+-]?Sans|Fraunces|Poppins|Manrope|Outfit|Montserrat|Roboto|Open[ _+-]?Sans|Satoshi|General[ _+-]?Sans|Clash[ _+-]?Display|Cabinet[ _+-]?Grotesk|Lato|Raleway|Nunito|Figtree)\b
RULES

_ui_files() { # tracked UI sources, minus generated, vendored and test files
  git -c core.quotePath=false ls-files -- '*.tsx' '*.jsx' '*.ts' '*.js' '*.vue' '*.svelte' '*.astro' \
      '*.html' '*.css' '*.scss' '*.mdx' 2>/dev/null \
    | grep -vE '(^|/)(node_modules|dist|build|out|\.next|vendor|coverage|public)/|\.(test|spec|stories)\.|(^|/)(__tests__|tests?|e2e)/|\.min\.|\.d\.ts$' || true
}

_ui_hash() { local h; read -r h _ < <(cksum <<<"${1//[[:space:]]/}"); printf '%06x' $((h % 16777216)); }

# Old report rows (| id | severity | where | ...) against this run's "id<TAB>file" lines.
# A UI- id gone from this run but with the same rule in the same file is likely renamed (the
# id scheme can change between versions); R-, J- and DG- ids need the rendered or judgment pass.
_ui_since() { # $1 report, $2 current hits, $3 hits dropped by ignore.md
  local rep="$1" cur="$2" ign="$3" id where rule alt a rows claimed=$'\n' old=$'\n'
  local nf=0 no=0 nn=0 nh=0
  echo "-- since $rep"
  rows="$(awk -F'|' '/^[[:space:]]*\|/ {
      id = $2; w = $4; gsub(/[`[:space:]]/, "", id); gsub(/`/, "", w)
      sub(/^[[:space:]]+/, "", w); sub(/[[:space:]].*$/, "", w); sub(/:[0-9]+(-[0-9]+)?$/, "", w)
      if (id ~ /^(UI-[0-9][0-9]-[0-9a-f]+|R-|J-|DG-)/) print id "\t" w }' "$rep")"
  while IFS=$'\t' read -r id _; do old+="$id"$'\n'; done <<<"$rows"
  while IFS=$'\t' read -r id where; do
    [[ -z "$id" ]] && continue
    case "$id" in
      UI-[0-9][0-9]-*) ;;
      *) echo "  check by hand  $id ${where:+($where)}"; nh=$((nh + 1)); continue ;;
    esac
    if [[ "$cur" == *$'\n'"$id"$'\t'* ]]; then echo "  still open     $id"; no=$((no + 1)); continue; fi
    if [[ "$ign" == *$'\n'"$id"$'\t'* ]]; then echo "  accepted       $id (listed in .ui-review/ignore.md)"; continue; fi
    rule="${id%-*}"
    # an id the report already lists, or one claimed by an earlier rename, is not a rename target
    alt="$(printf '%s' "$cur" | UI_SKIP="$old$claimed" awk -F'\t' -v r="$rule-" -v f="$where" \
      'BEGIN { n = split(ENVIRON["UI_SKIP"], s, "\n"); for (i = 1; i <= n; i++) if (s[i] != "") taken[s[i]] = 1 }
       index($1, r) == 1 && $2 == f && !($1 in taken) { print $1 }' | tr '\n' ' ')"
    if [[ -n "$where" && -n "$alt" ]]; then
      echo "  renamed?       $id -> ${alt% } (same rule, same file: read the line to confirm)"
      for a in $alt; do claimed+="$a"$'\n'; done; no=$((no + 1)); continue
    fi
    echo "  fixed          $id ${where:+($where)}"; nf=$((nf + 1))
  done <<<"$rows"
  while IFS=$'\t' read -r id where; do
    [[ -z "$id" || "$old" == *$'\n'"$id"$'\n'* || "$claimed" == *$'\n'"$id"$'\n'* ]] && continue
    echo "  new            $id ($where)"; nn=$((nn + 1))
  done <<<"$cur"
  echo "   since: $nf fixed, $no still open, $nn new, $nh to check by hand"
}

run_ui_scan() {
  local target="${1:-.}" since="${2:-}" root
  if [[ -n "$since" ]]; then
    [[ "$since" == /* ]] || since="$PWD/$since"
    [[ -f "$since" ]] || { echo "x ui-scan: --since report not found: $since" >&2; return 2; }
  fi
  root="$(git -C "$target" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x ui-scan: not a git repo: $target" >&2; return 2; }
  cd "$root" || return 2
  local -a files=()
  local f
  while IFS= read -r f; do [[ -f "$f" ]] && files+=("$f"); done < <(_ui_files)
  if [[ ${#files[@]} -eq 0 ]]; then echo "-- ui-scan: no tracked UI source files"; return 2; fi
  echo "-- ui-scan ($root, ${#files[@]} files)"

  local ignore=".ui-review/ignore.md" ign="" ignored=0 hits=0 cats=" " seen=$'\n' keys=$'\n'
  local found=$'\n' dropped=$'\n'
  [[ -f "$ignore" ]] && ign="$(cat "$ignore")"
  # The id hashes what matched, not the whole line, so editing the rest of the line keeps it;
  # a repeat of the same match in the same file gets its ordinal.
  _ui_emit() { # $1 rule, $2 file, $3 line, $4 label, $5 text shown, $6 id basis (default $5)
    local basis="${6:-$5}" k=1 fid key
    basis="${basis//[[:space:]]/}"; key="$1|$2|$basis"
    while [[ "$keys" == *$'\n'"$key#$k"$'\n'* ]]; do k=$((k + 1)); done
    keys+="$key#$k"$'\n'
    if (( k == 1 )); then fid="$1-$(_ui_hash "$2|$basis")"; else fid="$1-$(_ui_hash "$2|$basis|$k")"; fi
    [[ "$seen" == *$'\n'"$fid"$'\n'* ]] && return; seen+="$fid"$'\n'
    [[ -n "$ign" && "$ign" == *"$fid"* ]] && { ignored=$((ignored + 1)); dropped+="$fid"$'\t'"$2"$'\n'; return; }
    found+="$fid"$'\t'"$2"$'\n'
    local t="${5#"${5%%[![:space:]]*}"}"
    printf '  %-14s %-40s %s | %s\n' "$fid" "$2${3:+:$3}" "$4" "${t:0:90}"
    hits=$((hits + 1)); [[ "$cats" == *" $1 "* ]] || cats+="$1 "
  }
  local id label re unless ln text
  shopt -s nocasematch
  while IFS=$'\t' read -r id label re unless; do
    [[ -z "$id" ]] && continue
    while IFS=: read -r f ln text; do
      [[ -z "$f" ]] && continue
      [[ -n "$unless" && "$text" =~ $unless ]] && continue
      _ui_emit "$id" "$f" "$ln" "$label" "$text" "$(grep -oEi -m1 -- "$re" <<<"$text" | head -1)"
    done < <(grep -nEiH -- "$re" "${files[@]}" 2>/dev/null || true)
  done <<<"$_UI_RULES"
  shopt -u nocasematch

  local radii
  radii="$( { grep -ohE '\brounded-(sm|md|lg|xl|2xl|3xl|\[[^]]+\])' "${files[@]}" 2>/dev/null || true; } | sort -u | wc -l | tr -d ' ')"
  (( radii > 4 )) && _ui_emit UI-19 "(project)" "" "more than 4 radii" "$radii distinct rounded-* values (one to three radii read as a system)" radii
  if grep -qE '"(framer-motion|motion)"[[:space:]]*:' package.json 2>/dev/null \
     && ! grep -qE 'reducedMotion=|useReducedMotion' "${files[@]}" 2>/dev/null; then
    _ui_emit UI-20 package.json "" "motion without reduced-motion config" "no <MotionConfig reducedMotion=\"user\"> (its default ignores the OS setting)"
  fi

  local -a zeb=() emp=() cand=()
  local tag='<(table|tbody)[[:space:]>]' lower kit fed prim
  # Data tables by behavior: rows come from data (.map or items/rows/data=) or a HeroUI/NextUI
  # <Table> (zebra and empty state are its props). The file that defines Table owns zebra; the
  # one that feeds it owns the empty state. A static <table> is layout.
  # A file whose every table is hidden from assistive tech (aria-hidden, role=presentation)
  # holds pictures of tables. One perl pass reads whole files, so tags may span lines.
  while IFS= read -r f; do cand+=("$f"); done < <(perl -0777 -ne 'next unless /<(table|tbody)[\s>]|<Table[\s>]/;
      my @t = /<[Tt]able\b([^>]*)>/g;
      print "$ARGV\n" unless @t && !grep { !/aria-hidden(\s*=\s*["\x27{]*true|\s|$)|role\s*=\s*["\x27](presentation|none)/ } @t' \
      "${files[@]}" 2>/dev/null || true)
  if (( ${#cand[@]} > 0 )); then
    lower=$'\n'"$(grep -lE "$tag" "${cand[@]}" 2>/dev/null || true)"$'\n'
    kit=$'\n'"$(grep -lE '@(heroui|nextui-org)/' "${cand[@]}" 2>/dev/null || true)"$'\n'
    fed=$'\n'"$(grep -lE '\.map\(|[[:space:]](items|rows|data)=\{' "${cand[@]}" 2>/dev/null || true)"$'\n'
    prim=$'\n'"$(grep -lE '(function|const) Table([^A-Za-z0-9_]|$)' "${cand[@]}" 2>/dev/null || true)"$'\n'
    for f in "${cand[@]}"; do
      if [[ "$kit" == *$'\n'"$f"$'\n'* ]] || [[ "$lower" == *$'\n'"$f"$'\n'* && "$fed" == *$'\n'"$f"$'\n'* ]]; then
        zeb+=("$f"); emp+=("$f")
      elif [[ "$lower" == *$'\n'"$f"$'\n'* && "$prim" == *$'\n'"$f"$'\n'* ]]; then zeb+=("$f")
      elif [[ "$fed" == *$'\n'"$f"$'\n'* ]]; then emp+=("$f"); fi
    done
  fi
  if (( ${#zeb[@]} > 0 )); then
    while IFS= read -r f; do _ui_emit UI-23 "$f" "" "table without zebra rows" "rows share one background; alternate them (even:bg-*)"
    done < <(grep -LiE 'even:|odd:|nth-child\((even|odd)|striped|zebra' "${zeb[@]}" 2>/dev/null || true)
  fi
  if (( ${#emp[@]} > 0 )); then
    local empty_re='EmptyState|emptyContent|\.length[[:space:]]*(===?|<=?)[[:space:]]*[01]|!\w+\??\.length|no results|sin resultados|no hay|nothing (here|found)'
    local stem users
    local -a with_empty=()
    while IFS= read -r u; do with_empty+=("$u"); done < <(grep -liE "$empty_re" "${files[@]}" 2>/dev/null || true)
    # the empty state often lives in the parent that imports this file (matched by import path)
    while IFS= read -r f; do
      stem="${f##*/}"; stem="${stem%%.*}"
      [[ "$stem" == index ]] && { stem="${f%/*}"; stem="${stem##*/}"; }
      users=""
      (( ${#with_empty[@]} > 0 )) && users="$(grep -lE "from[[:space:]]*['\"][^'\"]*/$stem(/index)?(\.[jt]sx?)?['\"]" \
        "${with_empty[@]}" 2>/dev/null | grep -vxF "$f" || true)"
      [[ -n "$users" ]] && continue
      _ui_emit UI-24 "$f" "" "table without an empty state" "no branch for zero rows or zero results, here or in the parent that renders it"
    done < <(grep -LiE "$empty_re" "${emp[@]}" 2>/dev/null || true)
  fi

  local -a grids=()
  while IFS= read -r f; do grids+=("$f"); done < <(grep -lE 'grid-cols-[34]\b|repeat\((3|4|auto-fit|auto-fill)' "${files[@]}" 2>/dev/null || true)
  if (( ${#grids[@]} > 0 )); then
    # a colored tint only: gray/slate placeholders are avatars, not icon tiles
    local n='[^"'"'"'`]*' r='rounded-(full|xl|2xl|lg)' sz='\b(size|[hw])-(8|9|10|11|12|14|16)\b'
    local bg='bg-(red|orange|amber|yellow|lime|green|emerald|teal|cyan|sky|blue|indigo|violet|purple|fuchsia|pink|rose)-(50|100)'
    # the tint can also come from data: `${f.bg}` over items holding "bg-blue-100"
    local ip='\$\{[^}]*\}'
    local tile="($r$n$bg|$bg$n$r)" dyn="($r$n$ip|$ip$n$r)"
    while IFS= read -r f; do
      _ui_emit UI-28 "$f" "" "icon tile card grid" "tinted icon tile + title + description repeated in a grid; see the Cards note in signs.md"
    done < <({ grep -lE "$tile$n$sz|$sz$n$tile" "${grids[@]}"
               grep -lE "$dyn$n$sz|$sz$n$dyn" "${grids[@]}" | while IFS= read -r g; do grep -lE "$bg" "$g"; done
             } 2>/dev/null | sort -u || true)
  fi

  local big
  while IFS= read -r f; do
    [[ -f "$f" ]] || continue
    big="$(wc -c < "$f" | tr -d ' ')"
    (( big > 512000 )) && _ui_emit UI-27 "$f" "" "heavy image" "$((big / 1024)) KB (over 500 KB; resize, compress or serve webp/avif)" heavy-image
  done < <(git -c core.quotePath=false ls-files -- '*.png' '*.jpg' '*.jpeg' '*.gif' '*.webp' '*.avif' 2>/dev/null)

  [[ -f DESIGN.md ]] && echo "   DESIGN.md: present (the skill applies its Stop using / Preferences)" \
    || echo "   DESIGN.md: none (generic rules only; the design-guide skill writes one)"
  (( ignored > 0 )) && echo "   ignored: $ignored finding(s) listed in $ignore"
  [[ -n "$since" ]] && _ui_since "$since" "$found" "$dropped"
  if (( hits == 0 )); then echo "ok ui-scan: no candidates"; return 0; fi
  local ncat; ncat="$(wc -w <<<"$cats" | tr -d ' ')"
  echo "x ui-scan: $hits candidate(s) in $ncat rule(s); confirm each before reporting"
  return 1
}
