#!/usr/bin/env bash
# A built landing (dist/) with planted search defects and traps that must not be reported:
# a 404 without a title, a redirect stub, a thank-you page with noindex kept out of the
# sitemap, decorative alt="", JSON-LD wrapped in @graph, and a training-only bot block.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p dist/es dist/blog
S=https://sprout.example
page() { # $1 file, $2 lang, $3 title, $4 extra head, $5 body
  printf '<!doctype html><html lang="%s"><head><meta name="viewport" content="width=device-width, initial-scale=1"><title>%s</title>%s</head><body>%s</body></html>\n' "$2" "$3" "$4" "$5" > "dist/$1"
}
og='<meta property="og:title" content="Sprout"><meta property="og:image" content="'$S'/og.png"><meta property="og:image:alt" content="Seed boxes on a farm table">'
alt_en='<link rel="alternate" hreflang="en" href="'$S'/"><link rel="alternate" hreflang="es" href="'$S'/es/">'
ld='<script type="application/ld+json">{"@context":"https://schema.org","@graph":[{"@type":"WebSite","name":"Sprout","url":"'$S'/"},{"@type":"Organization","name":"Sprout"}]}</script>'
page index.html en "Seed orders for small farms | Sprout" \
  '<meta name="description" content="Order seed for small farms in Jalisco, delivered weekly."><link rel="canonical" href="'$S'/">'"$og$alt_en$ld" \
  '<h1>Seed orders for small farms</h1><img src="/leaf.svg" alt=""><p>We ship seed boxes every Monday to farms in Jalisco.</p>'
page es/index.html es "Pedidos de semilla para granjas pequeñas | Sprout" \
  '<meta name="description" content="Semilla para granjas pequeñas en Jalisco, cada semana."><link rel="canonical" href="'$S'/es/">'"$og" \
  '<h1>Pedidos de semilla</h1><p>Enviamos cajas cada lunes.</p>'
page pricing.html en "Pricing | Sprout" \
  '<meta name="description" content="Plans for farms."><link rel="canonical" href="/pricing">'"$og" \
  '<h1>Pricing</h1><h1>Plans</h1><img src="/plan.png"><p>Two plans.</p>'
page about.html en "Pricing | Sprout" \
  '<meta name="description" content="Plans for farms."><link rel="canonical" href="'$S'/about">'"$og"'<meta name="robots" content="noindex">' \
  '<h1>About</h1><p>Family run.</p>'
page team.html en "Pricing | Sprout" '<meta name="description" content="The people who pack your seed."><link rel="canonical" href="'$S'/team">'"$og" \
  '<h1>Team</h1><p>Four of us.</p>'
page app.html en "Sprout app" '<meta name="description" content="App."><link rel="canonical" href="'$S'/app">'"$og" \
  '<div id="root"></div><script src="/app.js"></script>'
page blog/first.html en "First harvest | Sprout" \
  '<meta name="description" content="Notes from the first harvest."><link rel="canonical" href="'$S'/blog/first">'"$og"'<script type="application/ld+json">{"@type": "BlogPosting", headline: "x"}</script>' \
  '<h1>First harvest</h1><p>It rained.</p>'
page thanks.html en "Thanks | Sprout" '<meta name="robots" content="noindex">' '<h1>Thanks</h1>'
printf '<!doctype html><html><head></head><body>Not found</body></html>\n' > dist/404.html
printf '<!doctype html><html><head><meta http-equiv="refresh" content="0;url=/pricing"></head></html>\n' > dist/plans.html
printf 'User-agent: *\nAllow: /\n\nUser-agent: GPTBot\nDisallow: /\n\nUser-agent: OAI-SearchBot\nDisallow: /\n\nSitemap: %s/sitemap-index.xml\n' "$S" > dist/robots.txt
printf '<?xml version="1.0" encoding="UTF-8"?><sitemapindex xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><sitemap><loc>%s/sitemap-0.xml</loc></sitemap></sitemapindex>\n' "$S" > dist/sitemap-index.xml
{ printf '<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
  for u in / /es/ /pricing /team /about /app /blog/first /old-page; do printf '<url><loc>%s%s</loc></url>' "$S" "$u"; done
  printf '</urlset>\n'; } > dist/sitemap-0.xml
printf '# Sprout\n\n> Seed orders for small farms in Jalisco.\n\n## Pages\n\n- [Pricing](/pricing): plans\n- [Guide](/guide): how to plant\n' > dist/llms.txt
printf 'png' > dist/og.png
g add -A; g commit -qm init
