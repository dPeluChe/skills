# seo-scan checks

## Contents

- The checks: SEO-01 to SEO-18
- Severity by id
- Skipped on purpose
- Not measured by the scan

Reviewed: 2026-12. Each id is what `flowkit seo-scan` prints; the finding id adds a hash of the
page and what matched (never the message wording), so it survives the next run. Ids listed in
`.seo-review/ignore.md` are dropped and counted. Each finding prints its severity in brackets,
from the table in `scripts/lib/seo_checks.py` that mirrors § Severity by id (a test fails
when the two disagree). Sources are the official pages; Google's
own docs win over any blog when they disagree.

| Id | Checks | Finding when | Note when | Source |
|---|---|---|---|---|
| SEO-01 | indexing and snippet | a `noindex` page (or `none`, which is `noindex, nofollow`) is in the sitemap; `nosnippet` or `max-snippet:0` on an indexable page (it also removes the page from AI Overviews input); `<meta name="bingbot">` with `noindex` or `none` | `unavailable_after` set; `<meta name="bingbot">` with `ai-training:disallow`, `ai-grounding:disallow` or `ai-grounding:disallowextended` (Bing's AI preferences, `aeo.md`: the owner's choice, regular Bing results unchanged); SPA shells on deep routes that carry `noindex` (a valid pattern when those routes are not meant to be indexed; kept out of the duplicate checks) | developers.google.com/search/docs/crawling-indexing/block-indexing, /robots-meta-tag; Bing Webmaster Guidelines (bingbot meta) |
| SEO-02 | `<title>` | missing, more than one on the page, or the same on two indexable pages | | developers.google.com/search/docs/appearance/title-link |
| SEO-03 | meta description | missing, more than one on the page, or the same on two indexable pages | | developers.google.com/search/docs/appearance/snippet |
| SEO-04 | `<h1>` | none on the page | more than one (structure, not ranking); none or several when the page is an empty JS shell (SEO-13 already says why); pages that skip a heading level (`<h2>` then `<h4>`) outside `nav`, `footer` and `aside`, one note for the site | title-link (Google reads the main visible title) |
| SEO-05 | `<html lang>` | missing or not a BCP 47 tag (RFC 5646 syntax: `es-419`, `en-001`, `zh-Hant-TW` and any case pass) | | developers.google.com/search/docs/specialty/international/localized-versions; RFC 5646 |
| SEO-06 | canonical | more than one, relative, or pointing to a page not in the build | none on the page; points to another host | developers.google.com/search/docs/crawling-indexing/consolidate-duplicate-urls |
| SEO-07 | hreflang | not a BCP 47 tag, the set does not list the page itself, a target in the build does not link back, a set of two or more languages without `x-default`, a target on a git host, a preview or platform host (`vercel.app`, `netlify.app`, `pages.dev`), `localhost` or `example.*`, or on the other form (www or apex) of the canonical host | a target on another host, which is right only when it is the official language version; pages in two or more languages with no hreflang at all | localized-versions; not assessed: a valid tag outside the ISO 639-1 / ISO 3166-1 alpha-2 form Google documents (`es-419`) |
| SEO-08 | JSON-LD | does not parse, `@type` not a string or list of strings, `@context` not schema.org, BreadcrumbList under 2 items, WebSite without name and url, `logo` or `image` pointing at a hashed build asset (`/_astro/`, `/_next/static/`, `/static/media/`, a content hash in the file name) | FAQPage or HowTo (no Search benefit); Product or SoftwareApplication with no rating or review (not rich-result eligible) | developers.google.com/search/docs/appearance/structured-data/search-gallery, /sd-policies |
| SEO-09 | robots.txt and sitemap | `/` closed for every crawler, a search bot that cannot fetch `/` (RFC 9309: its own groups combined, else `*`; longest rule wins, a tie goes to `Allow`), no sitemap, a sitemap that does not parse, a listed URL not in the build, blocked by robots.txt for Googlebot or `*`, on another scheme or host than the canonicals, or whose page has another canonical; an indexable page missing from the sitemap (a canonical to another route excepted) | no robots.txt, no `Sitemap:` line, `/` closed to `*` while some bots have their own group, a training bot blocked, a `__usage_ai-training` group (the shared do-not-train preference, `aeo.md`) | developers.google.com/search/docs/crawling-indexing/sitemaps/build-sitemap; RFC 9309; each bot's docs in `aeo.md` |
| SEO-10 | Open Graph and share card | no `og:title` or `og:image`, an `og:url` that is not the page's canonical, a relative `og:image`, an `og:image` that is a hashed build asset, or one over 5 MB in the build | no `og:image:alt`; no `og:image:width` and `og:image:height`; no `twitter:card`; an SVG image; over 1 MB; a PNG or JPEG under 600 px on its short side or outside 1.6 to 2.1 wide (1200x630 is the documented size) | ogp.me; developers.facebook.com/docs/sharing/webmasters/images |
| SEO-11 | image `alt` | an `<img>` with no `alt` attribute | | WCAG 1.1.1 (`alt=""` is right for decoration) |
| SEO-12 | `llms.txt` | present but not starting with an H1, or linking to pages not in the build | absent (optional) | llmstxt.org |
| SEO-13 | empty JS shell | under 50 words in the HTML and an empty `#root`, `#__next` or `#app` | | ai-optimization-guide (indexed and snippet-eligible first); AI search bots do not run JavaScript |
| SEO-14 | brand icons (home page) | no favicon (no `<link rel="icon">` and no `/favicon.ico`); a declared icon, `apple-touch-icon` or web manifest not in the build; a manifest that does not parse or lists no icons, or an icon it lists not in the build | no `apple-touch-icon`; a manifest without a 192x192 or 512x512 icon; whether a brand guide (`DESIGN.md`) exists to judge the icons and card against (`judgment.md` § Brand) | developers.google.com/search/docs/appearance/favicon-in-search; web.dev/articles/add-manifest; developer.apple.com (configuring web applications) |
| SEO-15 | internal links | an `<a href>` on the site's own host to a path not in the build (URL-decoded, after `<base href>`; on a project site the home canonical's base path, and a root-absolute link outside it is broken; a flat `x.html` page resolves as `/x` and `/x.html`; `<template>` content is inert and skipped) | pages no internal link points to (a meta refresh counts as a link, noindex pages too); a link not in the build when the build is a JS app or has host rewrites (`_redirects`, `vercel.json`, `netlify.toml`, `_routes.json`, `static.json`, in the build or the repo root) is not assessed | developers.google.com/search/docs/crawling-indexing/links-crawlable |
| SEO-16 | mixed content | an https site whose page loads an image (`src`, `srcset`, video `poster`), script, stylesheet, icon, iframe or media over `http://` (`localhost` and `127.0.0.1` excepted) | not assessed when no page has a canonical URL | developer.mozilla.org/docs/Web/Security/Mixed_content |
| SEO-17 | viewport | no `<meta name="viewport">` on an indexable page | | developers.google.com/search/docs/crawling-indexing/mobile/mobile-sites-mobile-first-indexing |
| SEO-18 | image size | an `<img>` without both `width` and `height`, an inline `aspect-ratio`, an `aspect-*` or `absolute` class, `position:absolute` or next/image `fill`: the layout shifts as it loads (CLS) | | web.dev/articles/optimize-cls |

## Severity by id

The report takes severity from here, so two runs grade the same finding the same way. Blocks
and weakens are corrections; polish is an improvement. Raise a row one level only with a
reason in the Fix column (an `og:image` 404 on the page the owner shares the most).

| Severity | Ids | Why |
|---|---|---|
| blocks | SEO-01, SEO-06 (canonical to a missing page), SEO-09 (search bot or `/` blocked, sitemap missing or broken), SEO-13 for AI search bots | the page cannot be found, or cannot be shown |
| weakens | SEO-02, SEO-03, SEO-06 (relative or duplicate), SEO-07, SEO-08, SEO-09 (an indexable page missing from the sitemap, a listed URL not in the build), SEO-13 for Google, SEO-15, SEO-16, SEO-17 | found but badly shown, split, or slow to be discovered |
| polish | SEO-04, SEO-05, SEO-10, SEO-11, SEO-12, SEO-14, SEO-18 | structure, sharing, brand and accessibility, not crawling |

- **SEO-04 is structure, not ranking.** Google has said publicly that several `<h1>` on a page
  do not hurt it; it reads the main visible title. No `<h1>` at all is a polish row; a second
  one is a note (the scan prints it as one), never ranked above a broken canonical.
- **SEO-10 and SEO-11 are sharing and accessibility.** Open Graph shapes the link card on
  social and chat apps; `alt` is WCAG. Neither changes whether a page is crawled; label the
  row "sharing" or "accessibility", not "SEO".
- **SEO-13 depends on the reader.** AI search bots do not run JavaScript, so an empty shell
  blocks them. Googlebot renders JavaScript in a second, later pass, so for Google it delays
  and risks, it does not block. Say both.
- **SEO-07 hosts:** the scan flags a missing `x-default` and targets on hosts that cannot be
  a language version (a git host, a preview host, the www or apex twin of the canonical
  host). A typo domain looks like any other host to it: that note is yours to judge. A target
  on another origin the owner confirms is the official language version stays not assessed.
- **SEO-15 to SEO-18 are crawl and page experience.** A broken internal link is a dead end
  for the crawler and the reader; mixed content gets blocked or flagged by the browser; no
  viewport renders the desktop layout on a phone, the version Google indexes; an image with no
  size moves the layout (CLS, a Core Web Vital). None blocks indexing on its own.
- **SEO-14 is brand, not ranking.** A missing favicon leaves a blank icon in tabs, bookmarks
  and Google's result list; it never blocks indexing.
- **SEO-08 and SEO-10 hashed assets:** a `logo`, `image` or `og:image` pointing at a hashed
  build asset (`/_astro/logo.<hash>.png`) breaks on the next build that touches the file; use
  a stable path such as `/logo.png`. A home page with no `Organization` or
  `Person`/`ProfilePage` is a judgment row (`judgment.md`).

## Skipped on purpose

- **Redirect stubs** (`<meta http-equiv="refresh">`) and **error pages** (`404.html`,
  `500.html`): no title, h1 or description expected.
- **`noindex` pages** are out of the duplicate, h1, canonical and social checks: a thank-you
  or preview page is fine as long as it is not in the sitemap.
- **`alt=""`** is correct for decorative images; only a missing attribute counts.
- **Links to other hosts, anchors, `mailto:` and `tel:`** are not followed (SEO-15); a link to a
  file the build has (a PDF, an image) counts as found. Mixed content is judged only when the
  canonicals say the site is https (SEO-16); a plain `<a href="http://...">` is navigation, not
  a loaded resource.
- **Several robots metas** are read together, as Google combines their directives; only what
  they say counts (SEO-01), not how many there are. A `<title>` inside an inline `<svg>` is the
  icon's name, not a second page title.
- **`@graph` and `@type` lists** are read as the entities inside them.
- **Astro's `sitemap-index.xml`** is followed to its child sitemaps.
- **hreflang to another origin** is not matched against the build. Its host is still checked:
  a git, preview or `example.*` host, `localhost` or the www/apex twin is a finding, any
  other host a note.
- **Training bots** (the training row in `aeo.md`) blocked is the owner's choice: a note,
  never a finding.
- **Cross-host canonicals** are notes: a project page that points to the company site on
  purpose leaves this site's results, which may be the plan.
- **hreflang targets on another origin** are not assessed (not in this build).
- **A `noindex` SPA shell** on deep routes (SEO-01 note): a valid choice, not duplicate
  pages, as long as `/` itself does not carry it.

## Not measured by the scan

Headers, redirects, what the live server answers, other hosts of the same build, the routes
of a single-page app, indexing and citations: `live.md` (`flowkit seo-live`) and the owner
tasks. Core Web Vitals: the scan reads lab LCP, CLS and TBT from a Lighthouse JSON already in
the repo (`lighthouse*.json`, `lhr-*.json` or `*.report.json` at the root, in `.lighthouseci/`,
`.seo-review/` or `.ui-review/`) and grades them against `live.md` § Owner-only data;
without one they are not assessed.
