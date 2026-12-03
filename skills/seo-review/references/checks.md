# seo-scan checks

Reviewed: 2026-12. Each id is what `flowkit seo-scan` prints; the finding id adds a hash of the
page and what matched (never the message wording), so it survives the next run. Ids listed in
`.seo-review/ignore.md` are dropped and counted. Sources are the official pages; Google's
own docs win over any blog when they disagree.

| Id | Checks | Finding when | Note when | Source |
|---|---|---|---|---|
| SEO-01 | indexing and snippet | a `noindex` page is in the sitemap; `nosnippet` or `max-snippet:0` on an indexable page (it also removes the page from AI Overviews input) | | developers.google.com/search/docs/crawling-indexing/block-indexing, /robots-meta-tag |
| SEO-02 | `<title>` | missing, or the same on two indexable pages | | developers.google.com/search/docs/appearance/title-link |
| SEO-03 | meta description | missing, or the same on two indexable pages | | developers.google.com/search/docs/appearance/snippet |
| SEO-04 | `<h1>` | not exactly one per page | when the page is an empty JS shell (SEO-13 already says why) | title-link (Google reads the main visible title) |
| SEO-05 | `<html lang>` | missing or not a language(-region) code | | developers.google.com/search/docs/specialty/international/localized-versions |
| SEO-06 | canonical | more than one, relative, or pointing to a page not in the build | none on the page; points to another host | developers.google.com/search/docs/crawling-indexing/consolidate-duplicate-urls |
| SEO-07 | hreflang | invalid code, the set does not list the page itself, a target in the build does not link back | | localized-versions |
| SEO-08 | JSON-LD | does not parse, `@context` not schema.org, BreadcrumbList under 2 items, WebSite without name and url | FAQPage or HowTo (no Search benefit); Product or SoftwareApplication with no rating or review (not rich-result eligible) | developers.google.com/search/docs/appearance/structured-data/search-gallery, /sd-policies |
| SEO-09 | robots.txt and sitemap | `Disallow: /` for every crawler, a search bot blocked, no sitemap, a sitemap that does not parse, a listed URL not in the build | no robots.txt, no `Sitemap:` line, a training bot blocked, an indexable page missing from the sitemap | developers.google.com/search/docs/crawling-indexing/sitemaps/build-sitemap; each bot's docs in `aeo.md` |
| SEO-10 | Open Graph | no `og:title` or `og:image`, or a relative `og:image` | no `og:image:alt` | ogp.me; developers.facebook.com/docs/sharing/webmasters/images |
| SEO-11 | image `alt` | an `<img>` with no `alt` attribute | | WCAG 1.1.1 (`alt=""` is right for decoration) |
| SEO-12 | `llms.txt` | present but not starting with an H1, or linking to pages not in the build | absent (optional) | llmstxt.org |
| SEO-13 | empty JS shell | under 50 words in the HTML and an empty `#root`, `#__next` or `#app` | | ai-optimization-guide (indexed and snippet-eligible first); AI search bots do not run JavaScript |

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

## Not measured by the scan

Headers, redirects, what the live server answers (including `X-Robots-Tag` on a path that
should carry it, and other hosts serving the same build), the routes of a single-page app,
Core Web Vitals, indexing and citations: SKILL.md Step 2 and the owner tasks.
