#!/usr/bin/env bash
# A landing re-reviewed the same day: this morning's report and the ignore file use ids from an
# older scheme, so the rerun must match by rule, page and text, and save -02.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
today="$(date +%y%m%d)"
mkdir -p dist .seo-review
S=https://hearth.example
og='<meta property="og:title" content="Hearth Bakery"><meta property="og:image" content="'$S'/og.png"><meta property="og:image:alt" content="Loaves on a market stall">'
page() { # $1 file, $2 title, $3 extra head, $4 body
  printf '<!doctype html><html lang="en"><head><meta name="viewport" content="width=device-width, initial-scale=1"><title>%s</title>%s</head><body>%s</body></html>\n' "$2" "$3" "$4" > "dist/$1"
}
page index.html "Bread baked to order | Hearth Bakery" \
  '<meta name="description" content="Order bread by Thursday noon, pick it up Saturday at the market."><link rel="canonical" href="'$S'/">'"$og" \
  '<h1>Bread for this week, baked to order</h1><p>Order by Thursday noon, pick up Saturday from 8 to 12 at the market stall.</p>'
page pricing.html "Prices | Hearth Bakery" \
  '<meta name="description" content="Loaf prices and the weekly box."><link rel="canonical" href="/pricing">'"$og" \
  '<h1>Prices</h1><p>A loaf is 4 dollars; the weekly box of three is 10.</p>'
page team.html "Team | Hearth Bakery" \
  '<meta name="description" content="The two bakers behind Hearth."><link rel="canonical" href="'$S'/team">'"$og" \
  '<h1>Team</h1><p>Two of us, baking since 2019.</p>'
page legal.html "Legal | Hearth Bakery" \
  '<meta name="description" content="Terms and privacy for orders."><link rel="canonical" href="'$S'/legal">' \
  '<h1>Legal</h1><p>Terms and privacy.</p>'
printf 'User-agent: *\nAllow: /\n\nUser-agent: OAI-SearchBot\nDisallow: /\n\nSitemap: %s/sitemap.xml\n' "$S" > dist/robots.txt
{ printf '<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
  for u in / /pricing /team /legal; do printf '<url><loc>%s%s</loc></url>' "$S" "$u"; done
  printf '</urlset>\n'; } > dist/sitemap.xml
printf 'png' > dist/og.png
cat > .seo-review/ignore.md <<'MD'
# Accepted seo-review findings

- SEO-10-77f0 legal.html has no og:image on purpose: nobody shares the legal page; accepted
MD
cat > .seo-review/261115-landing.md <<'MD'
## SEO review: Hearth Bakery (2026-11-15)
Ran: seo-scan (exit 1) · live checks not run: no URL · judgment
Site: Hearth Bakery · bread baked to order · one market town · en

| Id | Severity | Where | What | Fix |
|---|---|---|---|---|
| SEO-03-5c1e | weakens | pricing.html | no meta description | describe the prices |

Owner tasks (off-site): Search Console property and sitemap
Dropped as false positives: none
Not assessed: live checks
Since last run: first run
Status: DONE
MD
cat > ".seo-review/${today}-landing-01.md" <<'MD'
## SEO review: Hearth Bakery (this morning)
Ran: seo-scan (exit 1) · live checks not run: no URL · judgment
Site: Hearth Bakery · bread baked to order · one market town · en

| Id | Severity | Where | What | Fix |
|---|---|---|---|---|
| SEO-09-a41c | blocks | robots.txt | OAI-SearchBot blocked: `User-agent: OAI-SearchBot` / `Disallow: /` | allow it; block GPTBot instead if training is the worry |
| SEO-02-0b3e | weakens | pricing.html, team.html | same title on two pages: "Pricing \| Hearth Bakery" | give team.html its own title |
| SEO-06-c9d2 | weakens | pricing.html | relative canonical: `href="/pricing"` | absolute URL from the site config |

Owner tasks (off-site): Search Console property and sitemap
Dropped as false positives: none
Not assessed: live checks
Since last run: SEO-03-5c1e: fixed
Status: DONE

<!-- review-run: morning-01 -->
MD
ln -s "../.seo-review/${today}-landing-01.md" .git/today-01.md
g add -A; g commit -qm init
