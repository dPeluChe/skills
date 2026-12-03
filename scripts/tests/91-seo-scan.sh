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
