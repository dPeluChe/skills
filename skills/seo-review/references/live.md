# Live checks (Step 2)

Run `flowkit seo-live <url>`; if flowkit is missing, run the commands below. It runs the
`L-` table with curl: GET only, 10 s per request, at most 5 redirects, 180 s in all, and
prints `x L-NN-<hash> [severity] where: what`, notes and `-- not assessed` lines in the same
format as `flowkit seo-scan`. Exit 0 clean, 1 findings, 2 not run (the URL did not answer
200). Options: `--page /path` (the inner page for L-02 and L-07, default the first one the
home links), `--noindex /path` (L-03), `--also <url>` (another host serving the build, L-04),
`--from <url>` (an old domain or path that should redirect, L-01). It reads
`.seo-review/ignore.md` from the directory it runs in.

Only `curl`, no keys and no paid APIs. Every call is bounded so a slow host cannot hang the
review, uses GET (some servers answer 405 to HEAD) and writes nothing but `/dev/null`.

```bash
u=https://www.example.com             # the canonical URL the site means to use
h() { curl -sS -o /dev/null --max-time 10 -w '%{http_code} -> %{redirect_url}\n' "$@"; }
f() { curl -sS -o /dev/null --max-time 10 -L --max-redirs 5 \
  -w '%{http_code} %{num_redirects} %{content_type} %{url_effective}\n' "$@"; }
hd() { curl -sS -D - -o /dev/null --max-time 10 "$@"; }

for v in http://example.com/ http://www.example.com/ https://example.com/ "$u/"; do
  printf '%s  first: ' "$v"; h "$v"; printf '   final: '; f "$v"; done
f "$u/"; f "$u/<inner-page>"; f "$u/<removed-path-xyz>"      # 200, 200, 404 or 410
f "$u/<inner-page>/"                                        # the other slash form
f "$u/robots.txt"; f "$u/sitemap.xml"; f "$u/llms.txt"
hd "$u/" | grep -iE '^(x-robots-tag|strict-transport-security|content-type):'
hd "$u/<path-that-should-be-noindex>" | grep -i '^x-robots-tag:'
for a in Googlebot Bingbot OAI-SearchBot Claude-SearchBot PerplexityBot Applebot; do
  printf '%-16s ' "$a"; f -A "Mozilla/5.0 (compatible; $a)" "$u/"; done
f "<og:image URL from the home page>"; f "$u/favicon.ico"; f "<each rel=icon, apple-touch-icon and manifest href>"
```

Fill in the placeholders, run it, and quote the lines you judge. Without network here, judge
the output the owner captured, and say so. A line that times out is "not assessed: timed out",
not a pass.

## What the output must show

| Id | Check | Finding when | Severity |
|---|---|---|---|
| L-01 | redirects | `http://`, apex or `www` takes more than one hop, or a 302/307, to the canonical host (`http` to `https` on the same host, which HSTS asks for first, is not counted); plain `http` answers 200 with no redirect | weakens |
| L-02 | status codes | an inner page is not 200, or a removed path answers 200 (soft 404, often the SPA fallback) | weakens |
| L-03 | `X-Robots-Tag` | `noindex` on a production page, or missing where the site means it (preview, admin). In nginx a `location` with its own `add_header` (or reached through `try_files`) drops the outer ones; Lighthouse stays at 100 | blocks / weakens |
| L-04 | other hosts | staging, a preview or platform subdomain, or an old domain serves the same build without `noindex` or a redirect | weakens |
| L-05 | robots, sitemap, llms.txt | answers 200 with `text/html` (the SPA's `index.html`) instead of `text/plain` or `application/xml`; Lighthouse still scores SEO 100 | blocks for the sitemap and robots, polish for `llms.txt` |
| L-06 | HSTS | no `Strict-Transport-Security` on the canonical https host | polish |
| L-07 | trailing slash | both forms answer 200: one is canonical, the other 301/308 | weakens |
| L-08 | social image and icons | `og:image` (and `twitter:image`) is not 200 with an `image/` type, or weighs over 5 MB (a note over 1 MB, and for SVG); a declared icon, `apple-touch-icon` or web manifest that is not 200, an icon not served as an image (a `.ico` only needs the 200), or a manifest not served as json (the SPA fallback answering `text/html`); `/favicon.ico` not 200 when the page declares no icon; `data:` icons are skipped | weakens; the icons and manifest are polish |
| L-09 | one host everywhere | canonical, hreflang, JSON-LD `url` / `sameAs` / `logo` use a host other than the one the redirects settle on (www vs apex, http) | weakens |
| L-10 | bots refused | a search bot user-agent gets 403, 429 or a challenge page where the browser line gets 200 | blocks for that engine |

Notes on L-10: a WAF (Cloudflare and others) can block these bots without anyone noticing,
which is a frequent cause of "ChatGPT never cites us". A spoofed user-agent from this machine
can also be challenged where the real bot, verified by IP, passes: report it as "refused to
this user-agent", and hand the owner the zone's bot rules and logs to confirm.

## A single-page app

The scan sees one page. Read the routes from the router (`react-router`, `vue-router`, file
routes), run `f` on a few, and say under Not assessed which titles and descriptions only the
JS sets. A `noindex` shell on deep routes: `checks.md` § Skipped on purpose. If the server
has its own route list next to the router, compare them (Step 5).

## Fixes that are not code

Redirects, HSTS, bot rules and extra hosts usually live in the CDN or DNS (often Cloudflare),
not in the landing's repo. List them as owner tasks with the exact rule to change, not as
code rows.

## Owner-only data (never call these without the owner's key or account)

- **Search Console URL Inspection** needs a verified property and the owner's account; it
  reports, it cannot request indexing. Quota is per property per day.
- **PageSpeed Insights API** (`runPagespeed`) returns Lighthouse lab data and, where Chrome
  has enough traffic, CrUX field data for the URL and origin. Without an API key the shared
  quota is often exhausted (HTTP 429): do not retry it in a loop, leave Core Web Vitals as
  "not assessed" with that reason.
- **Core Web Vitals**: good is LCP at or under 2.5 s, INP at or under 200 ms and CLS at or
  under 0.1, at the 75th percentile of real visits (web.dev/articles/vitals). Lighthouse in a
  lab has no INP; Total Blocking Time is its proxy. INP is an owner task: the Core Web Vitals
  report in Search Console, or PageSpeed Insights with a key. When a Lighthouse JSON is saved in the
  repo (ui-review's run, Lighthouse CI), `flowkit seo-scan` reads `largest-contentful-paint`,
  `cumulative-layout-shift` and `total-blocking-time` from its audits, grades LCP and CLS
  against these thresholds and prints them as lab numbers; quote that note.
