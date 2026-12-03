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
if grep -q 'x SEO-13' "$TMP/ss6.log" && ! grep -q 'x SEO-04' "$TMP/ss6.log" \
   && grep -q 'note: SEO-04 index.html: 0 <h1>, a consequence of SEO-13' "$TMP/ss6.log" \
   && grep -q "not assessed: SEO-13 routes of this single-page app" "$TMP/ss6.log"; then
  ok "seo-scan: an empty SPA shell is one finding (SEO-04 noted under SEO-13) and its routes are not assessed"
else nope "seo-scan: SPA shell (see $TMP/ss6.log)"; fi
