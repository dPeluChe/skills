# seo-scan checks

Reviewed: 2026-12. Each id is what `flowkit seo-scan` prints; the finding id adds a hash of the
page and what matched (never the message wording), so it survives the next run. Ids listed in
`.seo-review/ignore.md` are dropped and counted. Sources are the official pages; Google's
own docs win over any blog when they disagree.

| Id | Checks | Finding when | Note when | Source |
|---|---|---|---|---|
| SEO-01 | indexing and snippet | a `noindex` page (or `none`, which is `noindex, nofollow`) is in the sitemap; `nosnippet` or `max-snippet:0` on an indexable page (it also removes the page from AI Overviews input); `<meta name="bingbot">` with `noindex` or `none` | `unavailable_after` set; SPA shells on deep routes that carry `noindex` (a valid pattern when those routes are not meant to be indexed; kept out of the duplicate checks) | developers.google.com/search/docs/crawling-indexing/block-indexing, /robots-meta-tag; Bing Webmaster Guidelines (bingbot meta) |
| SEO-02 | `<title>` | missing, or the same on two indexable pages | | developers.google.com/search/docs/appearance/title-link |
| SEO-03 | meta description | missing, or the same on two indexable pages | | developers.google.com/search/docs/appearance/snippet |
| SEO-04 | `<h1>` | not exactly one per page | when the page is an empty JS shell (SEO-13 already says why) | title-link (Google reads the main visible title) |
| SEO-05 | `<html lang>` | missing or not a BCP 47 tag (RFC 5646 syntax: `es-419`, `en-001`, `zh-Hant-TW` and any case pass) | | developers.google.com/search/docs/specialty/international/localized-versions; RFC 5646 |
| SEO-06 | canonical | more than one, relative, or pointing to a page not in the build | none on the page; points to another host | developers.google.com/search/docs/crawling-indexing/consolidate-duplicate-urls |
| SEO-07 | hreflang | not a BCP 47 tag, the set does not list the page itself, a target in the build does not link back | | localized-versions; not assessed: a valid tag outside the ISO 639-1 / ISO 3166-1 alpha-2 form Google documents (`es-419`) |
| SEO-08 | JSON-LD | does not parse, `@type` not a string or list of strings, `@context` not schema.org, BreadcrumbList under 2 items, WebSite without name and url | FAQPage or HowTo (no Search benefit); Product or SoftwareApplication with no rating or review (not rich-result eligible) | developers.google.com/search/docs/appearance/structured-data/search-gallery, /sd-policies |
| SEO-09 | robots.txt and sitemap | `/` closed for every crawler, a search bot that cannot fetch `/` (RFC 9309: its own groups combined, else `*`; longest rule wins, a tie goes to `Allow`), no sitemap, a sitemap that does not parse, a listed URL not in the build, blocked by robots.txt for Googlebot or `*`, on another scheme or host than the canonicals, or whose page has another canonical | no robots.txt, no `Sitemap:` line, `/` closed to `*` while some bots have their own group, a training bot blocked, an indexable page missing from the sitemap | developers.google.com/search/docs/crawling-indexing/sitemaps/build-sitemap; RFC 9309; each bot's docs in `aeo.md` |
| SEO-10 | Open Graph | no `og:title` or `og:image`, or a relative `og:image` | no `og:image:alt` | ogp.me; developers.facebook.com/docs/sharing/webmasters/images |
| SEO-11 | image `alt` | an `<img>` with no `alt` attribute | | WCAG 1.1.1 (`alt=""` is right for decoration) |
| SEO-12 | `llms.txt` | present but not starting with an H1, or linking to pages not in the build | absent (optional) | llmstxt.org |
| SEO-13 | empty JS shell | under 50 words in the HTML and an empty `#root`, `#__next` or `#app` | | ai-optimization-guide (indexed and snippet-eligible first); AI search bots do not run JavaScript |

## Severity by id

The report takes severity from here, so two runs grade the same finding the same way. Blocks
and weakens are corrections; polish is an improvement. Raise a row one level only with a
reason in the Fix column (an `og:image` 404 on the page the owner shares the most).

| Severity | Ids | Why |
|---|---|---|
| blocks | SEO-01, SEO-06 (canonical to a missing page), SEO-09 (search bot or `/` blocked, sitemap missing or broken), SEO-13 for AI search bots | the page cannot be found, or cannot be shown |
| weakens | SEO-02, SEO-03, SEO-06 (relative or duplicate), SEO-07, SEO-08, SEO-09 (an indexable page missing from the sitemap, a listed URL not in the build), SEO-13 for Google | found but badly shown, split, or slow to be discovered |
| polish | SEO-04, SEO-05, SEO-10, SEO-11, SEO-12 | structure, sharing and accessibility, not crawling |

- **SEO-04 is structure, not ranking.** Google has said publicly that several `<h1>` on a page
  do not hurt it; it reads the main visible title. No `<h1>` at all is worth a row; a second
  one is a note at most, never ranked above a broken canonical.
- **SEO-10 and SEO-11 are sharing and accessibility.** Open Graph shapes the link card on
  social and chat apps; `alt` is WCAG. Neither changes whether a page is crawled; label the
  row "sharing" or "accessibility", not "SEO".
- **SEO-13 depends on the reader.** AI search bots do not run JavaScript, so an empty shell
  blocks them. Googlebot renders JavaScript in a second, later pass, so for Google it delays
  and risks, it does not block. Say both.
- **SEO-07 by hand where the scan is silent:** a bilingual or multilingual set without
  `x-default`, or a target on a host that is not a language version of this site (a git
  host, a typo domain), splits the set: weakens. A target on another origin the owner
  confirms is the official language version stays not assessed.
- **SEO-08 by hand:** `logo`, `image` or `og:image` pointing at a hashed build asset
  (`/_astro/logo.<hash>.png`, any content hash in the name) breaks on the next build that
  touches the file; use a stable path such as `/logo.png`. A home page with no
  `Organization` or `Person`/`ProfilePage` is a judgment row (`judgment.md`).

## Skipped on purpose

- **Redirect stubs** (`<meta http-equiv="refresh">`) and **error pages** (`404.html`,
  `500.html`): no title, h1 or description expected.
- **`noindex` pages** are out of the duplicate, h1, canonical and social checks: a thank-you
  or preview page is fine as long as it is not in the sitemap.
- **`alt=""`** is correct for decorative images; only a missing attribute counts.
- **`@graph` and `@type` lists** are read as the entities inside them.
- **Astro's `sitemap-index.xml`** is followed to its child sitemaps.
- **Training bots** (the training row in `aeo.md`) blocked is the owner's choice: a note,
  never a finding.
- **Cross-host canonicals** are notes: a project page that points to the company site on
  purpose leaves this site's results, which may be the plan.
- **hreflang targets on another origin** are not assessed (not in this build).
- **A `noindex` SPA shell.** An SPA that serves its shell on every route but `/`, with
  `<meta name="robots" content="noindex">` in it, has chosen not to index those routes: a
  valid pattern, not duplicate pages, as long as `/` itself does not carry it.

## Not measured by the scan

Headers, redirects, what the live server answers, other hosts of the same build, the routes
of a single-page app, indexing and citations: `live.md` and the owner tasks. Core Web Vitals
are measured by neither this scan nor ui-review: `live.md` says where the numbers come from.
