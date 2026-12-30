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
if [[ "$rc" -eq 1 && -z "$m" ]] && ! grep -qE 'x SEO-.*(404.html|plans.html|thanks.html|index.html: [0-9]+ <img> without alt)' "$TMP/ss1.log" \
   && ! grep -q 'x SEO-08-.*index.html' "$TMP/ss1.log"; then
  ok "seo-scan: the eval fixture's defects are found; 404, redirect stub, noindex thank-you, alt=\"\" and @graph pass"
else nope "seo-scan: fixture (rc=$rc, missing:$m, see $TMP/ss1.log)"; fi

# ids pinned, and the page lines judgment rows quote from (verbatim, capped at five pages)
m="$(missing_lines "$TMP/ss1.log" 'x SEO-02-' 'x SEO-11-' 'note: page index.html: title "Seed orders for small farms | Sprout" · h1 "Seed orders for small farms"' \
  'note: page app.html: title "Sprout app" · h1 none' 'note: page: ')"
if [[ -z "$m" && "$(grep -c 'note: page [^:]*: title' "$TMP/ss1.log")" -eq 5 ]]; then
  ok "seo-scan: SEO-02 and SEO-11 ids; title and h1 printed verbatim for five pages, the rest counted"
else nope "seo-scan: page lines (missing:$m, see $TMP/ss1.log)"; fi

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
S=https://e.example
pg() { # $1 file, $2 lang, $3 canonical url, $4 extra head, $5 title; one page with a correct head
  mkdir -p "$(dirname "$1")"
  printf '<!doctype html><html lang="%s"><head><title>%s</title><meta name="description" content="d %s"><link rel="canonical" href="%s"><meta property="og:title" content="t"><meta property="og:image" content="%s/og.png">%s</head><body><h1>x</h1></body></html>\n' \
    "$2" "${5:-T $1}" "$1" "$3" "$S" "${4:-}" > "$1"
}
SE="$TMP/seo-edge"
pg "$SE/dist/index.html" en "$S/" '<link rel="alternate" hreflang="en" href="'$S'/"><link rel="alternate" hreflang="es" href="https://es.other.example/">'
pg "$SE/dist/es/index.html" es "$S/es" '<meta name="robots" content="index, follow"><meta name="robots" content="noindex">'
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

# SEO-02 and SEO-03 on a missing title and a shared description; the near miss is a page with both
SD="$TMP/seo-dup"; mkdir -p "$SD/dist"
printf '<!doctype html><html lang="en"><head><meta name="description" content="Same"></head><body><h1>A</h1></body></html>\n' > "$SD/dist/a.html"
printf '<!doctype html><html lang="en"><head><title>B</title><meta name="description" content="Same"></head><body><h1>B</h1></body></html>\n' > "$SD/dist/b.html"
printf '<!doctype html><html lang="en"><head><title>C</title><meta name="description" content="Own"></head><body><h1>C</h1></body></html>\n' > "$SD/dist/index.html"
"$FLOWKIT" seo-scan "$SD" > "$TMP/ss-dup.log" 2>&1
m="$(missing_lines "$TMP/ss-dup.log" 'x SEO-02-' 'a.html: no <title>' 'x SEO-03-' "same description on 2 pages")"
if [[ -z "$m" ]] && ! grep -qE 'SEO-0[23]-[0-9a-f]+ .*index.html' "$TMP/ss-dup.log"; then
  ok "seo-scan: SEO-02 missing title and SEO-03 shared description pinned; a page with its own pass"
else nope "seo-scan: SEO-02/03 (missing:$m, see $TMP/ss-dup.log)"; fi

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

# field round 2 (#179 #180 #182 #183 #184 #200)
seo_py() { # $1 dir, $2 python patch applied before run(); for cases no fixture can reach
  python3 -I -c "import sys; sys.path.insert(0, '$REPO_DIR/scripts/lib'); import seo_scan as s; $2; sys.argv = ['seo_scan', '$1']; sys.exit(s.seo_json.run(s.main, 'seo-scan'))"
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
m="$(missing_lines "$TMP/ss14.log" 'n.html: noindex page listed in the sitemap' 'lists /a, which robots.txt blocks for *' \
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

# scanner follow-ups (#181 #186 #187 #191): severity per finding, Bing AI preferences, hreflang
# without x-default or to a foreign host, hashed assets, lab vitals from a Lighthouse JSON
SF="$TMP/seo-followups"; mkdir -p "$SF/dist/es"
hl='<link rel="alternate" hreflang="en" href="'$S'/"><link rel="alternate" hreflang="es" href="'$S'/es"><link rel="alternate" hreflang="fr" href="https://github.com/acme/site">'
pg "$SF/dist/index.html" en "$S/" "$hl"'<meta name="bingbot" content="ai-training:disallow, ai-grounding:disallow"><script type="application/ld+json">{"@context":"https://schema.org","@type":"Organization","name":"A","url":"'$S'/","logo":{"@type":"ImageObject","url":"'$S'/_astro/logo.Dk3j2xA9.png"}}</script>'
pg "$SF/dist/es/index.html" es "$S/es" "$hl"
printf '<!doctype html><html lang="en"><head><title>B</title><meta name="description" content="b"><link rel="canonical" href="%s/b"><meta property="og:title" content="t"><meta property="og:image" content="%s/assets/og-BxS3a9Qe.png"><link rel="alternate" hreflang="de" href="https://acme.de/"><link rel="alternate" hreflang="en" href="%s/b"></head><body><p>x</p></body></html>\n' "$S" "$S" "$S" > "$SF/dist/b.html"
printf 'User-agent: *\nAllow: /\n\nUser-agent: __usage_ai-training\nDisallow: /\n' > "$SF/dist/robots.txt"
printf '{"lighthouseVersion":"13.6.0","finalDisplayedUrl":"%s/","fetchTime":"2026-11-30T10:00:00Z","audits":{"largest-contentful-paint":{"numericValue":3100},"cumulative-layout-shift":{"numericValue":0.05},"total-blocking-time":{"numericValue":420}}}\n' "$S" > "$SF/lighthouse-mobile.json"
"$FLOWKIT" seo-scan "$SF" > "$TMP/ss16.log" 2>&1
m="$(missing_lines "$TMP/ss16.log" '[polish: structure] b.html: 0 <h1>' '[weakens] es/index.html: hreflang set en/es/fr has no x-default' \
  "hreflang 'fr' points at github.com, not a language version" "note: SEO-07 b.html: hreflang 'de' points at acme.de: right only if" \
  'JSON-LD logo https://e.example/_astro/logo.Dk3j2xA9.png is a hashed build asset' '[polish: sharing] b.html: og:image /assets/og-BxS3a9Qe.png is a hashed' \
  'bingbot"> ai-training:disallow on 1 page(s) (index.html)' 'ai-grounding:disallow on 1 page(s) (index.html): the page does not inform Bing and Copilot' \
  'note: SEO-09 robots.txt has a __usage_ai-training group (the whole site)' \
  'LCP 3.1 s (over the 2.5 s good threshold), CLS 0.05 (good, at or under 0.1), TBT 420 ms (lab proxy for INP)' \
  'not assessed: INP and field Core Web Vitals')"
if [[ -z "$m" ]] && ! grep -qE 'is blocked|ui-review surfaces|x SEO-07.* index.html: hreflang set|reciprocity for index.html -> /acme' "$TMP/ss16.log"; then
  ok "seo-scan: severity per finding, Bing AI metas and __usage_ai-training as notes, x-default, foreign hreflang host, hashed logo and og:image, lab vitals"
else nope "seo-scan: follow-ups (missing:$m, see $TMP/ss16.log)"; fi
if grep -q 'not assessed: Core Web Vitals (no Lighthouse JSON in the repo' "$TMP/ss1.log" && ! grep -q 'ui-review surfaces' "$TMP/ss1.log"; then
  ok "seo-scan: no Lighthouse JSON leaves Core Web Vitals not assessed, pointing at live.md"
else nope "seo-scan: vitals without a Lighthouse JSON (see $TMP/ss1.log)"; fi

# an indexable 200 page missing from the sitemap is a finding (weakens); one moved by
# canonical to another route of the build is not; two languages with no hreflang is a note
SU="$TMP/seo-unlisted"; mkdir -p "$SU/dist/es"
pg "$SU/dist/index.html" en "$S/"
pg "$SU/dist/a.html" en "$S/a"
pg "$SU/dist/old.html" en "$S/"
pg "$SU/dist/es/index.html" es "$S/es"
printf 'User-agent: *\nAllow: /\n\nSitemap: %s/sitemap.xml\n' "$S" > "$SU/dist/robots.txt"
printf '<?xml version="1.0"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>%s/</loc></url><url><loc>%s/es</loc></url></urlset>\n' "$S" "$S" > "$SU/dist/sitemap.xml"
"$FLOWKIT" seo-scan "$SU" > "$TMP/ss17.log" 2>&1
if grep -qE 'x SEO-09-[0-9a-f]+ +\[weakens\] /a: indexable page not in the sitemap' "$TMP/ss17.log" \
   && ! grep -q '/old: indexable page not in the sitemap' "$TMP/ss17.log" \
   && grep -q 'note: SEO-07 pages in en, es and no hreflang' "$TMP/ss17.log"; then
  ok "seo-scan: an indexable page missing from the sitemap is x SEO-09 [weakens]; a canonical move is not; en+es with no hreflang is a note"
else nope "seo-scan: unlisted page / no-hreflang note (see $TMP/ss17.log)"; fi

# #250: the share card: size, shape, format, weight and twitter:card, read from the build
SO="$TMP/seo-og"; mkdir -p "$SO/dist"
python3 -I - "$SO/dist" <<'PY'
import struct, sys, zlib
d = sys.argv[1]
def png(name, w, h, pad=0):
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    with open("%s/%s" % (d, name), "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + ihdr + struct.pack(">I", zlib.crc32(b"IHDR" + ihdr)) + b"\0" * pad)
png("good.png", 1200, 630); png("square.png", 400, 400); png("heavy.png", 1200, 630, 6 * 1024 * 1024)
open("%s/card.svg" % d, "w").write("<svg xmlns='http://www.w3.org/2000/svg'/>")
PY
og() { # $1 page, $2 image, $3 extra metas
  printf '<!doctype html><html lang="en"><head><title>%s</title><meta name="description" content="d %s"><link rel="canonical" href="%s/%s"><meta property="og:title" content="t"><meta property="og:image" content="%s/%s"><meta property="og:image:alt" content="a">%s</head><body><h1>x</h1></body></html>\n' \
    "$1" "$1" "$S" "$1" "$S" "$2" "$3" > "$SO/dist/$1.html"
}
full='<meta property="og:image:width" content="1200"><meta property="og:image:height" content="630"><meta name="twitter:card" content="summary_large_image">'
og good good.png "$full"; og square square.png "$full"; og vector card.svg "$full"; og heavy heavy.png "$full"; og bare good.png ""
"$FLOWKIT" seo-scan "$SO" > "$TMP/ss-og.log" 2>&1
m="$(missing_lines "$TMP/ss-og.log" 'square.html: og:image is 400x400' 'vector.html: og:image https://e.example/card.svg is SVG' \
  'heavy.html: og:image https://e.example/heavy.png weighs 6.0 MB' 'bare.html: no twitter:card' 'bare.html: no og:image:width')"
if [[ -z "$m" ]] && ! grep -vE 'note: page |SEO-1[5-8]' "$TMP/ss-og.log" | grep -q 'good.html'; then
  ok "seo-scan: share card checks (400x400, SVG, 6 MB, no twitter:card or size metas); a 1200x630 PNG with its metas is clean"
else nope "seo-scan: share card checks (missing:$m, see $TMP/ss-og.log)"; fi

# SEO-14: brand icons of the home page; a brand guide turns the gap into a judgment note
home() { pg "$1/dist/index.html" en "$S/" "$2" H; } # $1 site dir, $2 extra head
SI="$TMP/seo-icons"
home "$SI/bare" ""
home "$SI/broken" '<link rel="icon" href="/icon.svg"><link rel="manifest" href="/site.webmanifest">'
printf '{"name":"x","icons":[]}\n' > "$SI/broken/dist/site.webmanifest"
home "$SI/part" '<link rel="apple-touch-icon" href="/apple.png"><link rel="manifest" href="manifest.json">'
: > "$SI/part/dist/favicon.ico"; : > "$SI/part/dist/apple.png"; : > "$SI/part/dist/i192.png"; printf '# D\n' > "$SI/part/DESIGN.md"
printf '{"icons":[{"src":"i192.png","sizes":"192x192"},{"src":"/gone.png","sizes":"384x384 any"}]}\n' > "$SI/part/dist/manifest.json"
home "$SI/abs" '<link rel="icon" href="'$S'/gone.svg"><link rel="apple-touch-icon" href="https://cdn.other.example/a.png">'
home "$SI/clean" '<link rel="icon" href="/icon.svg" type="image/svg+xml"><link rel="apple-touch-icon" href="/apple.png"><link rel="manifest" href="/m.json">'
: > "$SI/clean/dist/icon.svg"; : > "$SI/clean/dist/apple.png"; : > "$SI/clean/dist/a.png"; : > "$SI/clean/dist/b.png"
printf '{"icons":[{"src":"/a.png","sizes":"192x192"},{"src":"/b.png","sizes":"512x512"}]}\n' > "$SI/clean/dist/m.json"
for c in bare broken part abs clean; do "$FLOWKIT" seo-scan "$SI/$c" > "$TMP/ss-ic-$c.log" 2>&1; done
m="$(missing_lines "$TMP/ss-ic-bare.log" '[polish: brand] index.html: no favicon' 'note: SEO-14 index.html: no apple-touch-icon' \
  'not assessed: SEO-14 brand fit of icons and card')"
m+="$(missing_lines "$TMP/ss-ic-broken.log" 'icon /icon.svg is not in the build' 'web manifest /site.webmanifest has no icons')"
m+="$(missing_lines "$TMP/ss-ic-abs.log" 'icon https://e.example/gone.svg is not in the build')"
m+="$(missing_lines "$TMP/ss-ic-part.log" 'web manifest icon /gone.png is not in the build' 'manifest.json: web manifest has no 512x512' \
  'note: SEO-14 brand guide DESIGN.md: judge icons')"
if [[ -z "$m" ]] && ! grep -qE 'no favicon|apple-touch-icon' "$TMP/ss-ic-part.log" && ! grep -qE ' x SEO-14|note: SEO-14' "$TMP/ss-ic-clean.log" && ! grep -q 'cdn.other' "$TMP/ss-ic-abs.log"; then
  ok "seo-scan: SEO-14 no favicon, a missing icon or manifest icon, an empty manifest, no 192/512; a complete set is clean"
else nope "seo-scan: SEO-14 icons (missing:$m, see $TMP/ss-ic-*.log)"; fi

# static hosts publish /page.html: a canonical and sitemap with .html name the build file
SH8="$TMP/seo-dothtml"
pg "$SH8/dist/index.html" en "$S/index.html"; pg "$SH8/dist/cuadrada.html" en "$S/cuadrada.html"
pg "$SH8/dist/svg.html" en "$S/nope.html"
printf '<?xml version="1.0"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>%s/index.html</loc></url><url><loc>%s/cuadrada.html</loc></url><url><loc>%s/svg.html</loc></url></urlset>\n' "$S" "$S" "$S" > "$SH8/dist/sitemap.xml"
"$FLOWKIT" seo-scan "$SH8" > "$TMP/ss-dothtml.log" 2>&1
if grep -q 'svg.html: canonical points to /nope.html' "$TMP/ss-dothtml.log" \
   && ! grep -qE 'SEO-0[69]-.*(cuadrada|index|lists /svg)' "$TMP/ss-dothtml.log"; then
  ok "seo-scan: /page.html in canonical and sitemap matches the build file; a canonical to a missing page is still SEO-06"
else nope "seo-scan: .html URLs (see $TMP/ss-dothtml.log)"; fi

# sites migrated as-is still publish .htm: the page is read and the sitemap entry resolves
SH9="$TMP/seo-dothtm"
pg "$SH9/dist/index.html" en "$S/"
printf '<!doctype html><html lang="en"><head><title>Old page</title></head><body><h1>Old</h1></body></html>\n' > "$SH9/dist/vieja.htm"
for f in ANTIGUA.HTM otra.Htm MAYUS.HTML; do cp "$SH9/dist/vieja.htm" "$SH9/dist/$f"; done
printf '<?xml version="1.0"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>%s/</loc></url><url><loc>%s/vieja.htm</loc></url><url><loc>%s/ANTIGUA.HTM</loc></url><url><loc>%s/otra.Htm</loc></url><url><loc>%s/MAYUS.HTML</loc></url><url><loc>%s/fantasma.html</loc></url></urlset>\n' "$S" "$S" "$S" "$S" "$S" "$S" > "$SH9/dist/sitemap.xml"
"$FLOWKIT" seo-scan "$SH9" > "$TMP/ss-dothtm.log" 2>&1
if grep -q 'vieja.htm: no meta description' "$TMP/ss-dothtm.log" && grep -q 'MAYUS.HTML: no meta description' "$TMP/ss-dothtm.log" \
   && ! grep -qE 'lists /(vieja.htm|ANTIGUA.HTM|otra.Htm|MAYUS.HTML)' "$TMP/ss-dothtm.log" && grep -q 'lists /fantasma.html' "$TMP/ss-dothtm.log"; then
  ok "seo-scan: .htm and upper-case .HTM/.HTML pages are checked like .html and their sitemap entries are pages in the build"
else nope "seo-scan: .htm pages (see $TMP/ss-dothtm.log)"; fi
SH10="$TMP/seo-pubhtm"; mkdir -p "$SH10/public"
printf '<!doctype html><html lang="en"><head><title>Old site</title></head><body><h1>Old</h1></body></html>\n' > "$SH10/public/index.htm"
"$FLOWKIT" seo-scan "$SH10" > "$TMP/ss-pubhtm.log" 2>&1
if grep -q 'index.htm: no meta description' "$TMP/ss-pubhtm.log"; then
  ok "seo-scan: a public/ with only index.htm is a build"
else nope "seo-scan: public/index.htm (see $TMP/ss-pubhtm.log)"; fi

# one page, one title and one description; og:url agrees with the canonical (host case and a trailing slash fold)
SH11="$TMP/seo-meta-dup"; mkdir -p "$SH11/dist"
hd='<meta property="og:title" content="t"><meta property="og:image" content="%s/og.png">'
printf '<!doctype html><html lang="en"><head><title>A</title><title>A2</title><meta name="description" content="a"><meta name="description" content="a2"><link rel="canonical" href="%s/a"><meta property="og:url" content="%s/b">'"$hd"'</head><body><h1>A</h1></body></html>\n' "$S" "$S" "$S" > "$SH11/dist/a.html"
printf '<!doctype html><html lang="en"><head><title>B</title><meta name="description" content="b"><link rel="canonical" href="%s/b"><meta property="og:url" content="%s/b/">'"$hd"'<svg><title>icon</title></svg></head><body><h1>B</h1></body></html>\n' "$S" "https://E.EXAMPLE" "$S" > "$SH11/dist/b.html"
printf '<!doctype html><html lang="en"><head><title>C</title><meta name="description" content="c"><link rel="canonical" href="/c"><meta property="og:url" content="%s/x">'"$hd"'</head><body><h1>C</h1></body></html>\n' "$S" "$S" > "$SH11/dist/c.html"
printf '<!doctype html><html lang="en"><head><title>D</title><meta name="description" content="d"><link rel="canonical" href="%s/d"><meta property="og:url" content="/d">'"$hd"'</head><body><h1>D</h1></body></html>\n' "$S" "$S" > "$SH11/dist/d.html"
printf '<!doctype html><html lang="en"><head><title>E</title><meta name="description" content="e"><link rel="canonical" href="%s/e"><meta property="og:url" content="%s/e#top">'"$hd"'</head><body><h1>E</h1></body></html>\n' "$S" "$S" "$S" > "$SH11/dist/e.html"
"$FLOWKIT" seo-scan "$SH11" > "$TMP/ss-metadup.log" 2>&1
m="$(missing_lines "$TMP/ss-metadup.log" 'a.html: 2 <title> elements' 'a.html: 2 meta descriptions' "a.html: og:url $S/b is not the canonical $S/a" \
  "d.html: og:url /d is not the canonical $S/d" "e.html: og:url $S/e#top is not the canonical $S/e")"
if [[ -z "$m" ]] && ! grep -qE '(b|c)\.html: (og:url|[0-9]+ <title>|[0-9]+ meta desc)' "$TMP/ss-metadup.log"; then
  ok "seo-scan: two titles or descriptions on a page and an og:url off the canonical (relative, or with a fragment) are findings; folded hosts, svg titles and relative canonicals are not"
else nope "seo-scan: duplicate metas and og:url (missing:$m, see $TMP/ss-metadup.log)"; fi

# SEO-15 to SEO-18: a broken internal link, mixed content, no viewport, an unsized image, a skipped
# heading level; mailto, anchors, other hosts, a file in the build and http navigation links pass
SL="$TMP/seo-links"; mkdir -p "$SL/dist/files"; : > "$SL/dist/files/a.pdf"
VP='<meta name="viewport" content="width=device-width, initial-scale=1">'
head_() { printf '<!doctype html><html lang="en"><head>%s<title>%s</title><meta name="description" content="%s page"><link rel="canonical" href="https://l.example%s"><meta property="og:title" content="t"><meta property="og:image" content="https://l.example/og.png"></head>' "$1" "$2" "$2" "$3"; }
{ head_ "$VP" Home /; printf '<body><h1>Home</h1><h2>A</h2><h3>B</h3><a href="/about">About</a> <a href="/missing">Gone</a> <a href="mailto:a@l.example">Mail</a> <a href="#top">Top</a> <a href="https://other.example/x">Other</a> <a href="/files/a.pdf">PDF</a> <a href="/flat">Flat</a><template><a href="/tpl-only">T</a><script src="http://cdn.example/tpl.js"></script></template><img src="/a.png" alt="a" width="10" height="10"></body></html>\n'; } > "$SL/dist/index.html"
{ head_ "" About /about; printf '<body><h1>About</h1><h2>A</h2><h4>B</h4><a href="/">Home</a> <a href="http://old.example/">Old site</a><img src="/b.png" alt="b" class="not-absolute"><script src="http://cdn.example/x.js"></script><video poster="http://localhost.evil.example/p.jpg"></video></body></html>\n'; } > "$SL/dist/about.html"
{ head_ "$VP" Lonely /lonely; printf '<body><h1>Lonely</h1></body></html>\n'; } > "$SL/dist/lonely.html"
# near misses: an encoded path, <base href>, a flat page's relative link, localhost, next/image fill, a footer <h4>
mkdir -p "$SL/dist/café" "$SL/dist/docs/guide"
{ head_ "$VP" Cafe /café/; printf '<body><h1>Café</h1><a href="/">Home</a></body></html>\n'; } > "$SL/dist/café/index.html"
{ head_ "$VP" Guide /docs/guide/; printf '<body><h1>Guide</h1></body></html>\n'; } > "$SL/dist/docs/guide/index.html"
{ head_ "$VP" Blog /blog; printf '<body><base href="/docs/"><h1>Blog</h1><a href="guide/">Guide</a> <a href="/caf%%C3%%A9/">Café</a> <a href="/">Home</a><img src="/c.png" alt="c" data-nimg="fill"><img src="/d.png" alt="d" class="absolute inset-0"><img src="/e.png" alt="e" class="inset-0 !absolute"><script src="http://localhost:3000/dev.js"></script><footer><h4>Links</h4></footer></body></html>\n'; } > "$SL/dist/blog.html"
{ head_ "$VP" Flat /flat; printf '<body><h1>Flat</h1><a href="blog">Blog</a> <a href="/">Home</a></body></html>\n'; } > "$SL/dist/flat.html"
"$FLOWKIT" seo-scan "$SL" > "$TMP/ss-links.log" 2>&1
: > "$SL/netlify.toml"; "$FLOWKIT" seo-scan "$SL" > "$TMP/ss-links2.log" 2>&1
# a project site under /repo/: a root-absolute link outside the base path is broken even when the build has the file
SP="$TMP/seo-prefix"; mkdir -p "$SP/dist/about"
printf '<!doctype html><html lang="en"><head>%s<title>P</title><link rel="canonical" href="https://p.example/repo/"></head><body><h1>P</h1><a href="/repo/about/">In</a> <a href="/about/">Out</a> <a href="about/">Rel</a></body></html>\n' "$VP" > "$SP/dist/index.html"
printf '<!doctype html><html lang="en"><head>%s<title>A</title><link rel="canonical" href="https://p.example/repo/about/"></head><body><h1>A</h1><a href="/repo/">Home</a></body></html>\n' "$VP" > "$SP/dist/about/index.html"
"$FLOWKIT" seo-scan "$SP" > "$TMP/ss-prefix.log" 2>&1
m="$(missing_lines "$TMP/ss-links.log" 'index.html: 1 link(s) to pages not in the build: /missing' \
  'about.html: 2 resource(s) over http:// on an https page' 'localhost.evil.example' 'about.html: no <meta name="viewport">' \
  'about.html: 1 <img> without width and height' 'note: SEO-04 1 page(s) skip a heading level (about.html h2 to h4)' \
  'note: SEO-15 1 page(s) no internal link points to (lonely.html)')"
m2="$(missing_lines "$TMP/ss-links2.log" 'not assessed: SEO-15 index.html: links to /missing, not in the build (served by netlify.toml?)')"
m2+="$(missing_lines "$TMP/ss-prefix.log" 'index.html: 1 link(s) to pages not in the build: /about/ (outside /repo/)')"
if [[ -z "$m$m2" ]] && ! grep -E ' x SEO|note: SEO-(04|15)' "$TMP/ss-links.log" \
   | grep -qE 'x SEO-1[6-8].*index.html|x SEO-1[5-8].*lonely.html|old.example|a.pdf|mailto|other.example|SEO-04 index|blog.html|flat.html|caf|tpl' \
   && ! grep -q 'x SEO-15' "$TMP/ss-links2.log"; then
  ok "seo-scan: SEO-15 to SEO-18 and the heading note; anchors, mail, other hosts, build files, http navigation, encoded paths, <base href>, flat pages, localhost, next fill, footer headings and <template> content pass; root-level host rewrites leave broken links not assessed; a link outside a project site's base path is broken"
else nope "seo-scan: links and page checks (missing:$m$m2, see $TMP/ss-links.log $TMP/ss-links2.log)"; fi
