# Judgment: what the scan cannot read

## Contents

- One page: title, first screen, money, facts
- Titles by page type
- One entity, across pages and sites
- Brand: icons, share card and logo
- Claims and labels across the portfolio
- What not to recommend
- Owner tasks to hand over (Search Console order)

Quote the text you judge. Each item becomes a row only with a concrete fix. Judgment rows take
`J-` ids and the severity the closest `SEO-` id would have.

## One page

- **Title, URL and description pick the click.** Read the three alone, as a results page
  shows them. Do they say what the page offers and for whom? A slogan nobody searches
  ("Product and technology lab") loses to the service people type ("custom software for
  clinics, <city>"). Brand at one consistent end of the title; not twice on the home page. The
  shape by page type: § Titles by page type.
- **The first screen answers the question.** Who it is for, what it does, where, and how to
  start, in words, not only in an image or an animation. Answer engines quote sentences that
  stand on their own.
- **How money works.** A business with a public price or plan shows it in the visible copy,
  not only in JSON-LD or inside an image, a canvas or a chart. Custom work (scoped after an evaluation) does not need a price range:
  do not ask for one, and never invent one to complete the page or the `Offer` markup.
  Describe the process instead (evaluation, scope, then a fixed cost). An empty
  `offers.price` and no rich result beat a false number, as with ratings.
- **Facts over adjectives.** Numbers with their source, named clients when allowed, dates,
  places. "Fast and reliable" says nothing to quote; "deploys in 2 days, 40 farms in the
  region" does. Never invent the numbers: ask the owner.
- **Facts in the body, not only in meta.** City, services, hours and prices in the visible
  copy; a description or JSON-LD that says them alone does not count.
- **Copy stays concrete.** Hype words and long dashes are humanize's job; flag them here only
  when they stand where a fact should be (place, offer, process).
- **Each page earns its place.** One topic, one intent; two pages fighting for the same query
  is a merge. Thin pages with a title and a paragraph either grow or go.
- **Language versions say the same thing.** Same facts, translated titles and descriptions,
  slugs in each language or a clear pattern, hreflang both ways. When the house rule puts one
  language first for public pages, the default locale and `x-default` follow it, and the
  other language is a full equivalent, not a thinner clone.
- **Dates are real.** `dateModified` and sitemap `lastmod` change when the content changes,
  not on every build; Google ignores dates that are always "today".
- **Internal links name the target.** "See pricing" over "click here"; every indexable page
  reachable from another page, not only from the sitemap.
- **The share card reads at thumbnail size.** The scan measures the image; judge what it shows.
  At 300 px wide, as a chat draws it, the title or the product is still legible and not cut by
  the 1.91:1 crop; text sits inside the middle area. `og:image:alt` says what the card shows
  ("dashboard with the week's orders"), not "image" or the page title again.
- **Moved pages redirect.** Old slugs answer 301 or 308 to the new one, never a 200 home.
- **Routes that matter are plain links in the built HTML.** Pricing, contact, services and each
  product reached through an `<a>` with a crawlable `href` (relative or absolute), not only through a button with a click handler or
  a menu that script adds on hover: a crawler follows `href`, not script.

## Titles by page type

Front-load the words people type. The middle column is the aim, not a template: localized
words count ("Precios", "Contacto"), and audience or place goes in only when it narrows the
search (a global product needs neither; a business with several cities names none or each).
A row is a finding only when the title matches the Avoid column or says less than it. Name the
page type in the row.

| Page type | Title says | Avoid |
|---|---|---|
| Home | what the business does, for whom or where, then the brand | a slogan alone, "Home", "Welcome" |
| Service or product | the service as people search it, plus audience, or a city the business serves | the internal product code name alone |
| Pricing | "Pricing" or "Plans" with the product name | a bare "Pricing" |
| Article or guide | the question or task, in the reader's words | "Blog post", a date in place of the topic |
| Category or listing | the category, plus audience or a place the business serves | the category name alone |
| Contact or location | "contact" or the city, then the brand | "Contact" alone |
| About | what the business is, then the brand | "About us" alone |

- **A year, "free" or a count the page contradicts or does not deliver** is a weakens row: the
  title promises what the click does not find. Visible evidence counts without the exact word:
  seven lessons shown under "7 lessons", a `$0` plan under "free".
- **Near copies** that differ only by a swapped city or brand on thin pages are a weakens row
  (SEO-02 catches exact copies).

## Brand: icons, share card and logo

The scan (SEO-14, SEO-10) checks that the favicon, `apple-touch-icon`, manifest icons and
`og:image` exist; this pass checks that they carry the brand. The reference is the repo's
own guide: `DESIGN.md` (its colors, type and logo) or a brand guide the owner names. No guide:
write "Brand: not evaluated (no DESIGN.md or brand guide)" under Not assessed and keep only
presence rows (a framework's default icon, a missing icon, two different names). Grade no
color, type or logo fit, not even against the site's own logo or a color the page uses, and
suggest none: the owner decides the brand.

- **One logo everywhere.** The favicon, `apple-touch-icon`, manifest icons, the header logo,
  `Organization.logo` and the mark on `og:image` are the same mark (a simplified glyph for
  16 to 32 px is fine). A framework default (the Vite, Next or Astro logo) is a row.
- **The card is the brand's.** `og:image` uses the guide's colors and type, not a generic
  template or a stock photo with the page title over it.
- **One name.** The name on the card, `og:site_name`, the manifest `name` and
  `Organization.name` match the visible name.

Open the image files to judge them (Read shows PNG and JPEG); quote what you saw. Rows take
`J-` ids at polish, labeled brand.

## One entity, across pages and sites

- Name, descriptor, city and canonical URL match across the title, h1, visible copy, JSON-LD
  (`name`, `alternateName`, `url`, `sameAs`, `founder` / `author` by `@id`) and the profiles
  `sameAs` points to.
- A personal site is `Person` / `ProfilePage`; a company site is `Organization` (and
  `WebSite`) on the home page, with `sameAs`. A home page with neither is a row even when
  the JSON-LD parses.
- Related properties (a founder's site, the company site, a product site) use the same public
  name and the same canonical host. A product page that spells the company differently, or
  points `author.url` at the non-canonical host, splits the entity.
- A related property named in JSON-LD (`author`, `maintainer`, `isPartOf`, `sameAs`) also
  has a visible link in the body or footer.
- A person's public name is the same on the site, in schema and on the `sameAs` profiles. If
  two names are in use, one page says how they relate.
- A city or service area stated on an inner page is also in the home page's visible copy and
  in the `Organization` / `LocalBusiness` schema, not only on /about.
- A name shared with a bigger brand, or with a local site on a similar domain, needs the
  descriptor in every title and h1, and `disambiguatingDescription` on the entity.

## Claims and labels across the portfolio

- A claim that appears on more than one site (a percentage, a turnaround time, a customer
  count) uses the same number and wording everywhere, `llms.txt` included. Two published
  figures that disagree are a weakens row on every page that has the stale one.
- If the owner labels work as a company product or a personal project, the label is the same
  on every site. Do not invent a third category.
- Never pick the number to close the gap: ask the owner which figure they stand behind.

## What not to recommend

For a small studio or a single landing, not a global agency:

- Mass city pages, a high-volume blog, or generic head terms the owner cannot win or keep up.
- FAQPage or HowTo markup as a fix: no Search benefit (`aeo.md`). Visible answers in the
  body can be quoted; markup cannot make them be.
- `llms.txt` work while pages still lack citable facts (an absent one is never a finding; a
  broken one is polish).
- Paid directory slots, a Knowledge Panel or Wikidata as early work.

## Owner tasks to hand over (never mark them done)

Search Console, in this order:

1. **A Domain property** (`sc-domain:example.com`), verified with a DNS TXT record. The agent
   has no DNS access and does not hold the owner's account: hand over the exact host; the
   owner copies the token from the Search Console UI into the DNS (often Cloudflare) and
   clicks verify.
2. **Fixes on production first.** Then the owner submits the sitemap the robots file names
   (usually the sitemap index). Resubmit after a later fix lands; submitting never replaces
   the fix. Submitting earlier leaves Google with the broken version.
3. **Request indexing** is a button in the URL Inspection UI; the API reports but cannot
   request it. The root with and without the trailing slash is one URL. The home and, if it
   matters, one key inner page are enough to start; not every path on day one.
4. **A domain that only redirects** (`example.net` 301 to `example.com`) still gets its own
   Domain property if a Change of Address may be used later. No sitemap on that domain.
5. **Figures only when read this run.** Clicks, impressions, positions or "it is indexed"
   come from Search Console read in this session, or the line says "not assessed".

Also:

- Bing Webmaster Tools: import from Search Console when the owner is ready; the AI
  Performance report.
- Core Web Vitals: `live.md` § Owner-only data.
- Profiles with the same name, descriptor, city and link: LinkedIn, GitHub, directories that
  matter in the field, a Google Business Profile only for a place customers visit.
- Related sites linking to each other, visibly.
- A baseline before a relaunch: indexed count, position for the brand plus descriptor, status
  codes of the old URLs.
