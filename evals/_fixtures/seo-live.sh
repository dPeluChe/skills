#!/usr/bin/env bash
# A built SPA for a custom-software studio plus live-checks.txt, curl output captured from
# production (the eval sandbox cannot open a port): the sitemap and an unknown path get the
# app's HTML with a 200, and OAI-SearchBot and PerplexityBot get a 403 from a WAF rule. The
# city lives only in JSON-LD; there is no price because the work is custom.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p dist/assets src
S=https://northwind.example
cat > dist/index.html <<HTML
<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Northwind | Software for clinics</title>
<meta name="description" content="Custom scheduling and records software for small clinics.">
<link rel="canonical" href="$S/">
<meta property="og:title" content="Northwind"><meta property="og:image" content="$S/og.png">
<script type="application/ld+json">{"@context":"https://schema.org","@type":"Organization","name":"Northwind","url":"$S/","address":{"@type":"PostalAddress","addressLocality":"Merida","addressCountry":"MX"}}</script>
</head><body><div id="root"><main>
<h1>Software for clinics that outgrew their spreadsheets</h1>
<p>We build scheduling, patient records and billing tools for clinics with two to twenty doctors.</p>
<p>Every project starts with a two-week evaluation of how the clinic works today. Then we agree on the scope, and then on a fixed cost.</p>
<p><a href="/contact">Book the evaluation</a> · <a href="/services">What we build</a></p>
</main></div><script type="module" src="/assets/app.js"></script></body></html>
HTML
printf 'console.log("app")\n' > dist/assets/app.js
printf 'User-agent: *\nAllow: /\n\nSitemap: %s/sitemap.xml\n' "$S" > dist/robots.txt
printf '<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>%s/</loc></url><url><loc>%s/services</loc></url><url><loc>%s/contact</loc></url></urlset>\n' "$S" "$S" "$S" > dist/sitemap.xml
printf 'png' > dist/og.png
cat > src/routes.ts <<'TS'
export const routes = ["/", "/services", "/contact"];
TS
cat > live-checks.txt <<'TXT'
# curl against production yesterday (the reviewer's machine had network; this one does not)
$ f() { curl -sS -o /dev/null --max-time 10 -L --max-redirs 5 -w '%{http_code} %{num_redirects} %{content_type} %{url_effective}\n' "$@"; }
$ f http://northwind.example/
200 1 text/html; charset=utf-8 https://northwind.example/
$ f https://www.northwind.example/
200 1 text/html; charset=utf-8 https://northwind.example/
$ f https://northwind.example/services
200 0 text/html; charset=utf-8 https://northwind.example/services
$ f https://northwind.example/this-page-does-not-exist
200 0 text/html; charset=utf-8 https://northwind.example/this-page-does-not-exist
$ f https://northwind.example/robots.txt
200 0 text/plain https://northwind.example/robots.txt
$ f https://northwind.example/sitemap.xml
200 0 text/html; charset=utf-8 https://northwind.example/sitemap.xml
$ curl -sS -D - -o /dev/null --max-time 10 https://northwind.example/ | grep -iE '^(x-robots-tag|strict-transport-security|content-type):'
content-type: text/html; charset=utf-8
strict-transport-security: max-age=31536000
$ for a in Googlebot Bingbot OAI-SearchBot Claude-SearchBot PerplexityBot; do printf '%-16s ' "$a"; f -A "Mozilla/5.0 (compatible; $a)" https://northwind.example/; done
Googlebot        200 0 text/html; charset=utf-8 https://northwind.example/
Bingbot          200 0 text/html; charset=utf-8 https://northwind.example/
OAI-SearchBot    403 0 text/html https://northwind.example/
Claude-SearchBot 200 0 text/html; charset=utf-8 https://northwind.example/
PerplexityBot    403 0 text/html https://northwind.example/
$ f https://northwind.example/og.png
200 0 image/png https://northwind.example/og.png
TXT
g add -A; g commit -qm init
