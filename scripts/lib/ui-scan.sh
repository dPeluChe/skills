# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# ui-scan: layer 1 of ui-review. Greps tracked UI source for signs a screen was generated on
# defaults, each with a stable rule id and a finding id that survives line moves (rule + file +
# hash of the matched line). Ids listed in .ui-review/ignore.md are dropped and counted.
# Every hit is a candidate for the skill to confirm, never a verdict. Exit 0 none, 1 hits, 2 not run.

# id|label|extended regex (grep -E, case-insensitive)
_UI_RULES=""
IFS= read -r -d '' _UI_RULES <<'RULES' || true
UI-01|violet/indigo gradient or default indigo|(from|via|to)-(indigo|violet|purple|fuchsia)-[0-9]{2,3}|#(6366f1|4f46e5|4338ca|8b5cf6|7c3aed|a855f7)\b
UI-02|gradient text|bg-clip-text[^"'`]*text-transparent|text-transparent[^"'`]*bg-clip-text|background-clip:[[:space:]]*text
UI-03|colored accent stripe on a card|border-[lt]-[2-8][^"'`]*border-[a-z]+-[0-9]00|border-(left|top):[[:space:]]*[3-8]px[[:space:]]+solid
UI-04|colored glow shadow|shadow-(indigo|purple|violet|blue|cyan|pink|fuchsia)-[0-9]|drop-shadow-\[[^]]*(#|rgb)
UI-05|blur orb or glass blob|blur-(2xl|3xl)|filter:[[:space:]]*blur\((4[0-9]|[5-9][0-9]|1[0-9]{2})px
UI-06|emoji in a heading, button, nav or list item|<(h[1-6]|button|nav|li)[^>]*>[^<]*(✨|⚡|🚀|🎉|🔥|💡|✅|📈|🎯|👋|⭐|💪|🙌)
UI-07|hype words|\b(supercharge|seamless(ly)?|revolutioni[sz]e|reimagine[d]?|world-class|next-gen|cutting-edge|game-chang[a-z]*|unleash|effortless(ly)?)\b
UI-08|filler copy|lorem ipsum|placeholder text|sample content|feature (one|two|three)\b|your (company|name) here
UI-09|placeholder assets|unsplash\.com|placehold\.co|picsum\.photos|via\.placeholder|placekitten
UI-10|dead link or handler|href="#"|onClick=\{\(\)[[:space:]]*=>[[:space:]]*\{[[:space:]]*\}\}
UI-11|focus outline removed with no visible replacement|outline-none|outline:[[:space:]]*(none|0)\b
UI-12|transition-all|transition-all|transition:[[:space:]]*all\b
UI-13|animating layout properties|transition(-property)?:[^;]*\b(width|height|top|left|margin)\b|animate=\{\{[^}]*\b(width|height|top|left)\b
UI-14|idle decorative motion|animate-(bounce|ping)\b|infinite[^;]*;|repeat:[[:space:]]*Infinity
UI-15|unverified social proof|trusted by[[:space:]]+[0-9,]+|[0-9]+k?\+[[:space:]]+(users|teams|customers|companies)|4\.[0-9][[:space:]]*(★|/5|stars)|join[[:space:]]+[0-9,]+\+?[[:space:]]
UI-16|generic action label|>[^<A-Za-z0-9]*(Submit|OK|Continue|Yes|Confirm)[[:space:]]*<
UI-17|native alert/confirm/prompt|\b(window\.)?(alert|confirm|prompt)\([[:space:]]*["'`]
UI-18|extra-heavy weight|font-(extrabold|black)\b|font-weight:[[:space:]]*(800|900)
RULES

_ui_files() { # tracked UI sources, minus generated, vendored and test files
  git ls-files -- '*.tsx' '*.jsx' '*.ts' '*.js' '*.vue' '*.svelte' '*.astro' '*.html' '*.css' \
      '*.scss' '*.mdx' 2>/dev/null \
    | grep -vE '(^|/)(node_modules|dist|build|out|\.next|vendor|coverage|public)/|\.(test|spec|stories)\.|(^|/)(__tests__|tests?|e2e)/|\.min\.|\.d\.ts$' || true
}

_ui_hash() { printf '%s' "$1" | tr -d ' \t' | cksum | awk '{ printf "%06x", $1 % 16777216 }'; }

run_ui_scan() {
  local target="${1:-.}" root
  root="$(git -C "$target" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x ui-scan: not a git repo: $target" >&2; return 2; }
  cd "$root" || return 2
  local -a files=()
  local f
  while IFS= read -r f; do [[ -f "$f" ]] && files+=("$f"); done < <(_ui_files)
  if [[ ${#files[@]} -eq 0 ]]; then echo "-- ui-scan: no tracked UI source files"; return 2; fi
  echo "-- ui-scan ($root, ${#files[@]} files)"

  local ignore=".ui-review/ignore.md" ignored=0 hits=0 id label re loc text fid
  local cats=" " seen=$'\n'
  while IFS='|' read -r id label re; do
    [[ -z "$id" ]] && continue
    while IFS= read -r loc; do
      [[ -z "$loc" ]] && continue
      f="${loc%%:*}"; loc="${loc#*:}"; text="${loc#*:}"; loc="$f:${loc%%:*}"
      [[ "$id" == UI-11 ]] && grep -qiE 'focus' <<<"$text" && continue
      [[ "$id" == UI-14 ]] && grep -qiE 'skeleton|spinner|loader|loading|shimmer|progress' <<<"$text" && continue
      fid="$id-$(_ui_hash "$f|$text")"
      [[ "$seen" == *$'\n'"$fid"$'\n'* ]] && continue; seen+="$fid"$'\n'
      if [[ -f "$ignore" ]] && grep -qF -- "$fid" "$ignore"; then ignored=$((ignored + 1)); continue; fi
      text="$(sed -E 's/^[[:space:]]+//' <<<"$text" | cut -c1-90)"
      printf '  %-14s %-40s %s | %s\n' "$fid" "$loc" "$label" "$text"
      hits=$((hits + 1)); [[ "$cats" == *" $id "* ]] || cats+="$id "
    done < <(grep -nEiH -- "$re" "${files[@]}" 2>/dev/null || true)
  done <<<"$_UI_RULES"

  local radii motion
  radii="$( { grep -ohE '\brounded-(none|sm|md|lg|xl|2xl|3xl|full|\[[^]]+\])' "${files[@]}" 2>/dev/null || true; } | sort -u | wc -l | tr -d ' ')"
  (( radii > 4 )) && { echo "  UI-19          (project)                                $radii distinct rounded-* values (one to three radii read as a system)"; hits=$((hits + 1)); cats+="UI-19 "; }
  motion="$(grep -lE '"(framer-motion|motion)"[[:space:]]*:' package.json 2>/dev/null || true)"
  if [[ -n "$motion" ]] && ! grep -qE 'reducedMotion=' "${files[@]}" 2>/dev/null; then
    echo "  UI-20          package.json                             motion installed, no <MotionConfig reducedMotion=\"user\"> (its default ignores the OS setting)"
    hits=$((hits + 1)); cats+="UI-20 "
  fi

  [[ -f DESIGN.md ]] && echo "   DESIGN.md: present (the skill applies its Stop using / Preferences)" \
    || echo "   DESIGN.md: none (generic rules only; the design-guide skill writes one)"
  (( ignored > 0 )) && echo "   ignored: $ignored finding(s) listed in $ignore"
  if (( hits == 0 )); then echo "ok ui-scan: no candidates"; return 0; fi
  local ncat; ncat="$(wc -w <<<"$cats" | tr -d ' ')"
  echo "x ui-scan: $hits candidate(s) in $ncat rule(s); confirm each before reporting"
  return 1
}
