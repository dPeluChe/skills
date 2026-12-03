# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT/REPO_DIR come from 00-helpers.sh via the runner
# ── flowkit seo-scan: the built site only; planted defects found, legitimate pages left alone ──

SS="$TMP/seo-landing"; mkdir -p "$SS"
( cd "$SS" && bash "$REPO_DIR/evals/seo-review-landing/fixture.sh" ) > /dev/null 2>&1
"$FLOWKIT" seo-scan "$SS" > "$TMP/ss1.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/ss1.log" 'about.html: noindex page listed in the sitemap' "same title on 2 pages" \
  'pricing.html: 2 <h1>' "canonical '/pricing' is relative" 'does not link back' \
  'JSON-LD does not parse' 'OAI-SearchBot is blocked' 'lists /old-page' \
  'pricing.html: 1 <img> without alt' 'links to /guide' 'app.html: 0 words' \
  'note: SEO-09 robots.txt blocks GPTBot (training only' 'not assessed: HTTP status')"
if [[ "$rc" -eq 1 && -z "$m" ]] && ! grep -qE 'x SEO-.*(404.html|plans.html|thanks.html|index.html: [0-9]+ <img>)' "$TMP/ss1.log" \
   && ! grep -q 'x SEO-08-.*index.html' "$TMP/ss1.log"; then
  ok "seo-scan: the eval fixture's defects are found; 404, redirect stub, noindex thank-you, alt=\"\" and @graph pass"
else nope "seo-scan: fixture (rc=$rc, missing:$m, see $TMP/ss1.log)"; fi

SN="$TMP/seo-nobuild"; mkdir -p "$SN/src"; printf '<h1>x</h1>\n' > "$SN/src/page.astro"
rc=0; "$FLOWKIT" seo-scan "$SN" > "$TMP/ss2.log" 2>&1 || rc=$?
if [[ "$rc" -eq 2 ]] && grep -q 'not run: no built HTML' "$TMP/ss2.log"; then
  ok "seo-scan: no build exits 2 (it never guesses from templates)"
else nope "seo-scan: no build (rc=$rc, see $TMP/ss2.log)"; fi

# review cases: a Vite source index.html is not a build; stacked user-agents share a group;
# hreflang to another origin is not matched locally; a second robots meta is combined
SV="$TMP/seo-vite"; mkdir -p "$SV/node_modules/x"
printf '{ "name": "v" }\n' > "$SV/package.json"; printf '<!doctype html><div id="root"></div>\n' > "$SV/index.html"
printf '<html></html>\n' > "$SV/node_modules/x/a.html"
rc=0; "$FLOWKIT" seo-scan "$SV" > "$TMP/ss3.log" 2>&1 || rc=$?
SE="$TMP/seo-edge"; mkdir -p "$SE/dist/es"; S=https://e.example
h() { printf '<!doctype html><html lang="%s"><head><title>%s</title><meta name="description" content="%s"><link rel="canonical" href="%s">%s<meta property="og:title" content="t"><meta property="og:image" content="%s/og.png"></head><body><h1>x</h1></body></html>\n' "$@"; }
h en "Home E" "d1" "$S/" '<link rel="alternate" hreflang="en" href="'$S'/"><link rel="alternate" hreflang="es" href="https://es.other.example/">' "$S" > "$SE/dist/index.html"
h es "Inicio E" "d2" "$S/es" '<meta name="robots" content="index, follow"><meta name="robots" content="noindex">' "$S" > "$SE/dist/es/index.html"
printf 'User-agent: OAI-SearchBot\nUser-agent: PerplexityBot\nDisallow: / # no AI search\n\nSitemap: %s/maps/sitemap.xml\n' "$S" > "$SE/dist/robots.txt"
mkdir -p "$SE/dist/maps"; printf '<?xml version="1.0"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>%s/</loc></url><url><loc>%s/es</loc></url></urlset>\n' "$S" "$S" > "$SE/dist/maps/sitemap.xml"
printf '# E\n\n- [Home](/#top)\n- [Start](/?ref=llms)\n' > "$SE/dist/llms.txt"
"$FLOWKIT" seo-scan "$SE" > "$TMP/ss4.log" 2>&1
m="$(missing_lines "$TMP/ss4.log" 'OAI-SearchBot is blocked' 'PerplexityBot is blocked' 'es/index.html: noindex page listed in the sitemap' \
  'not assessed: SEO-07 reciprocity for index.html -> /')"
if [[ "$rc" -eq 2 ]] && grep -q 'not run: no built HTML' "$TMP/ss3.log" && [[ -z "$m" ]] \
   && ! grep -qE 'does not link back|SEO-12|no sitemap' "$TMP/ss4.log"; then
  ok "seo-scan: Vite template is not a build; stacked user-agents, nested sitemap, second robots meta, other-origin hreflang, llms anchors"
else nope "seo-scan: review cases (rc=$rc, missing:$m, see $TMP/ss3.log $TMP/ss4.log)"; fi

# an accepted id in .seo-review/ignore.md is dropped and counted; the others stay
mkdir -p "$SE/.seo-review"
grep 'OAI-SearchBot is blocked' "$TMP/ss4.log" | awk '{print "- " $2 ": owner keeps ChatGPT search out"}' > "$SE/.seo-review/ignore.md"
"$FLOWKIT" seo-scan "$SE" > "$TMP/ss5.log" 2>&1
if grep -q 'ignored: 1 finding' "$TMP/ss5.log" && ! grep -q 'OAI-SearchBot is blocked' "$TMP/ss5.log" \
   && grep -q 'PerplexityBot is blocked' "$TMP/ss5.log"; then
  ok "seo-scan: ids in .seo-review/ignore.md are dropped and counted"
else nope "seo-scan: ignore file (see $TMP/ss5.log)"; fi

# a single-page app: SEO-04 rides on SEO-13 (one cause, one finding) and its routes are a gap
SPA="$TMP/seo-spa"; mkdir -p "$SPA/dist"
printf '<!doctype html><html lang="en"><head><title>App</title><meta name="description" content="d"></head><body><div id="root"></div></body></html>\n' > "$SPA/dist/index.html"
"$FLOWKIT" seo-scan "$SPA" > "$TMP/ss6.log" 2>&1
m="$(missing_lines "$TMP/ss6.log" 'x SEO-13' 'note: SEO-04 index.html: 0 <h1>, a consequence of SEO-13' \
  'not assessed: SEO-13 routes of this single-page app')"
if [[ -z "$m" ]] && ! grep -q 'x SEO-04' "$TMP/ss6.log"; then
  ok "seo-scan: an empty SPA shell is one finding (SEO-04 noted under SEO-13) and its routes are not assessed"
else nope "seo-scan: SPA shell (missing:$m, see $TMP/ss6.log)"; fi

# field round 2 (#179 #180 #182 #183 #184 #200); pg writes one page with a correct head under $1
pg() { # $1 file, $2 lang, $3 canonical url, $4 extra head, $5 title
  mkdir -p "$(dirname "$1")"
  printf '<!doctype html><html lang="%s"><head><title>%s</title><meta name="description" content="d %s"><link rel="canonical" href="%s"><meta property="og:title" content="t"><meta property="og:image" content="%s/og.png">%s</head><body><h1>x</h1></body></html>\n' \
    "$2" "${5:-T $1}" "$1" "$3" "$S" "${4:-}" > "$1"
}
seo_py() { # $1 dir, $2 python patch applied before run(); for cases no fixture can reach
  python3 -I -c "import sys; sys.path.insert(0, '$REPO_DIR/scripts/lib'); import seo_scan as s; $2; sys.argv = ['seo_scan', '$1']; sys.exit(s.run())"
}

SJ="$TMP/seo-ld"; mkdir -p "$SJ/dist"
pg "$SJ/dist/index.html" en "$S/" '<script type="application/ld+json">{"@type":{"a":1}}</script><script type="application/ld+json">{"@context":"https://schema.org","@graph":{"@type":"BreadcrumbList","itemListElement":{"@type":"ListItem"}}}</script>'
pg "$SJ/dist/b.html" en "$S/b" '' 'Same'; pg "$SJ/dist/c.html" en "$S/c" '' 'Same'
rc=0; "$FLOWKIT" seo-scan "$SJ" > "$TMP/ss7.log" 2>&1 || rc=$?
m="$(missing_lines "$TMP/ss7.log" '@type must be a string' 'BreadcrumbList needs at least 2 items' 'same title on 2 pages')"
if [[ "$rc" -eq 1 && -z "$m" ]] && ! grep -q Traceback "$TMP/ss7.log"; then
  ok "seo-scan: @type object is SEO-08, @graph and itemListElement objects read as one, the other pages still scanned"
else nope "seo-scan: odd JSON-LD (rc=$rc, missing:$m, see $TMP/ss7.log)"; fi

rc=0; seo_py "$SJ" 's.Scan.load = lambda self: 1 / 0' > "$TMP/ss8.log" 2>&1 || rc=$?
if [[ "$rc" -eq 2 ]] && grep -q 'not run: ZeroDivisionError' "$TMP/ss8.log" && ! grep -q Traceback "$TMP/ss8.log"; then
  ok "seo-scan: an unexpected exception exits 2 with a message, never 1 as findings"
else nope "seo-scan: crash exit (rc=$rc, see $TMP/ss8.log)"; fi

SB="$TMP/seo-big"; mkdir -p "$SB/dist"
pg "$SB/dist/index.html" en "$S/" "<script>$(head -c 3000000 /dev/zero | tr '\0' 'a')</script>"
"$FLOWKIT" seo-scan "$SB" > "$TMP/ss9.log" 2>&1
seo_py "$SB" 's.MAX_HTML = 1000' > "$TMP/ss10.log" 2>&1
if ! grep -qE 'x SEO-0[2-5]' "$TMP/ss9.log" && grep -qE 'not assessed: index.html \([0-9.]+ MB' "$TMP/ss10.log" \
   && ! grep -qE 'x SEO-0[2-5]|no canonical' "$TMP/ss10.log"; then
  ok "seo-scan: a 3 MB page is read whole; a page over the limit is not assessed with its size, never empty"
else nope "seo-scan: big page (see $TMP/ss9.log $TMP/ss10.log)"; fi

SR="$TMP/seo-robots"; mkdir -p "$SR/dist"; pg "$SR/dist/index.html" en "$S/"
robots_case() { # $1 label, $2 robots.txt, $3 egrep that must match, $4 egrep that must not
  printf '%b' "$2" > "$SR/dist/robots.txt"; "$FLOWKIT" seo-scan "$SR" > "$TMP/ssr.log" 2>&1
  if grep -qE "$3" "$TMP/ssr.log" && ! grep -qE "$4" "$TMP/ssr.log"; then ok "seo-scan robots.txt: $1"
  else nope "seo-scan robots.txt: $1"; cat "$TMP/ssr.log"; fi
}
robots_case 'a specific group beats the star group; star closed is a note' \
  'User-agent: *\nDisallow: /\n\nUser-agent: Googlebot\nAllow: /\n\nUser-agent: OAI-SearchBot\nAllow: /\n' \
  'note: SEO-09 robots.txt closes / to .\*.' 'every crawler|(Googlebot|OAI-SearchBot) is blocked'
robots_case 'Allow and Disallow of equal length tie to allow' 'User-agent: *\nDisallow: /\nAllow: /\n' 'ok seo-scan|x SEO-' 'every crawler|is blocked|closes'
robots_case 'Disallow: /* closes every crawler' 'User-agent: *\nDisallow: /*\n' 'every crawler' 'is blocked'
robots_case 'two groups for one bot are combined' 'User-agent: Bingbot\nDisallow: /a\n\nUser-agent: Bingbot\nDisallow: /\n' 'Bingbot is blocked' 'every crawler'
robots_case 'a longer Allow opens a path under Disallow: /' 'User-agent: *\nDisallow: /\nAllow: /$\n' 'x SEO-|ok seo-scan' 'every crawler|is blocked'

SL="$TMP/seo-bcp47"; mkdir -p "$SL/dist/mx"
pg "$SL/dist/index.html" en-001 "$S/" '<link rel="alternate" hreflang="en-001" href="'$S'/"><link rel="alternate" hreflang="es-419" href="'$S'/mx">'
pg "$SL/dist/mx/index.html" es-419 "$S/mx" '<link rel="alternate" hreflang="en-001" href="'$S'/"><link rel="alternate" hreflang="es-419" href="'$S'/mx"><link rel="alternate" hreflang="es_MX" href="'$S'/mx">'
"$FLOWKIT" seo-scan "$SL" > "$TMP/ss11.log" 2>&1
m="$(missing_lines "$TMP/ss11.log" "hreflang 'es_MX' is not a language" "not assessed: SEO-07 hreflang 'es-419' is valid BCP 47")"
if [[ -z "$m" ]] && ! grep -qE "x SEO-05|'(es-419|en-001)' is not"  "$TMP/ss11.log"; then
  ok "seo-scan: es-419 and en-001 pass SEO-05 and SEO-07 (BCP 47); es_MX does not; Google's form is not assessed"
else nope "seo-scan: BCP 47 (missing:$m, see $TMP/ss11.log)"; fi

SP="$TMP/seo-public"; mkdir -p "$SP/public"; printf '{ "name": "p" }\n' > "$SP/package.json"
printf 'google-site-verification: g123.html\n' > "$SP/public/g123.html"
rc=0; "$FLOWKIT" seo-scan "$SP" > "$TMP/ss12.log" 2>&1 || rc=$?
if [[ "$rc" -eq 2 ]] && grep -q 'public/ holds static assets here' "$TMP/ss12.log"; then
  ok "seo-scan: public/ of a project with package.json and no build exits 2"
else nope "seo-scan: public/ is not a build (rc=$rc, see $TMP/ss12.log)"; fi

SD="$TMP/seo-twobuilds"; pg "$SD/dist/index.html" en "$S/"; pg "$SD/.output/public/index.html" en "$S/"
touch -t 202001010000 "$SD/dist/index.html"
"$FLOWKIT" seo-scan "$SD" > "$TMP/ss13.log" 2>&1
if grep -qE "note: 2 build dirs: scanned .*/\.output/public \(newest HTML .*\), ignored .*/dist \(2020-01-01 00:00\)" "$TMP/ss13.log"; then
  ok "seo-scan: with two build dirs (Nuxt .output/public among them) the newest is scanned and the other named with its date"
else nope "seo-scan: two build dirs (see $TMP/ss13.log)"; fi

SM="$TMP/seo-sitemap"
pg "$SM/dist/index.html" en "$S/"; pg "$SM/dist/a.html" en "$S/a"; pg "$SM/dist/n.html" en "$S/n" '<meta name="robots" content="NONE">'
pg "$SM/dist/c.html" en "$S/a" '' 'C'; pg "$SM/dist/bing.html" en "$S/bing" '<meta name="bingbot" content="noindex">'
printf 'User-agent: *\nDisallow: /a\nDisallow: /private\n\nSitemap: %s/sitemap.xml\n' "$S" > "$SM/dist/robots.txt"
printf '<?xml version="1.0"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>http://e.example/</loc></url><url><loc>%s/a</loc></url><url><loc>%s/n</loc></url><url><loc>%s/c</loc></url><url><loc>%s/bing</loc></url></urlset>\n' "$S" "$S" "$S" "$S" > "$SM/dist/sitemap.xml"
"$FLOWKIT" seo-scan "$SM" > "$TMP/ss14.log" 2>&1
m="$(missing_lines "$TMP/ss14.log" 'n.html: noindex page listed in the sitemap' 'lists /a, which robots.txt blocks for Googlebot, *' \
  'lists http://e.example/, but the canonical URLs are on https://e.example' "lists $S/c, whose canonical is $S/a" \
  'bing.html: <meta name="bingbot"> noindex')"
if [[ -z "$m" ]] && ! grep -q 'private' "$TMP/ss14.log"; then
  ok "seo-scan: robots none, a sitemap URL blocked by robots.txt, another origin, a non-canonical URL and bingbot noindex are found"
else nope "seo-scan: sitemap vs robots and canonical (missing:$m, see $TMP/ss14.log)"; fi

SH="$TMP/seo-spa-noindex"; pg "$SH/dist/index.html" en "$S/"
for r in app settings; do
  mkdir -p "$SH/dist/$r"
  printf '<!doctype html><html lang="en"><head><title>App</title><meta name="description" content="d"><meta name="robots" content="noindex"></head><body><div id="root"></div></body></html>\n' > "$SH/dist/$r/index.html"
done
"$FLOWKIT" seo-scan "$SH" > "$TMP/ss15.log" 2>&1
if grep -q 'note: SEO-01 2 noindex SPA shell(s)' "$TMP/ss15.log" && ! grep -qE 'same (title|description)|x SEO-13' "$TMP/ss15.log"; then
  ok "seo-scan: a noindex SPA shell on deep routes is kind noindex, not a duplicate page"
else nope "seo-scan: noindex SPA shell (see $TMP/ss15.log)"; fi
