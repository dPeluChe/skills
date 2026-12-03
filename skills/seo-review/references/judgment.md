# Judgment: what the scan cannot read

Quote the text you judge. Each item becomes a row only with a concrete fix.

- **Title, URL and description pick the click.** Read the three alone, as a results page
  shows them. Do they say what the page offers and for whom? A slogan nobody searches
  ("Product and technology lab") loses to the service people type ("custom software,
  Guadalajara"). Brand at one consistent end of the title; not twice on the home page.
- **The first screen answers the question.** Who it is for, what it does, where, and how
  much or how to start, in words, not only in an image or an animation. Answer engines quote
  sentences that stand on their own.
- **Facts over adjectives.** Numbers with their source, named clients when allowed, dates,
  places. "Fast and reliable" says nothing to quote; "deploys in 2 days, 40 farms in Jalisco"
  does. Never invent the numbers: ask the owner.
- **Facts in the body, not only in meta.** City, services and prices in the visible copy;
  a description or JSON-LD that says them alone does not count.
- **One entity, told the same way.** Name, descriptor and city match across the title, h1,
  JSON-LD (`name`, `alternateName`, `sameAs`, `founder` by `@id`) and the external profiles.
  A person's site is a `Person`/`ProfilePage`, not an `Organization`. A name shared with a
  bigger brand needs the descriptor everywhere and `disambiguatingDescription`.
- **Each page earns its place.** One topic, one intent; two pages fighting for the same query
  is a merge. Thin pages with a title and a paragraph either grow or go.
- **Language versions say the same thing.** Same facts, translated titles and descriptions,
  slugs in each language or a clear pattern, hreflang both ways.
- **Dates are real.** `dateModified` and sitemap `lastmod` change when the content changes,
  not on every build; Google ignores dates that are always "today".
- **Internal links name the target.** "See pricing" over "click here"; every indexable page
  reachable from another page, not only from the sitemap.
- **Moved pages redirect.** Old slugs answer 301 or 308 to the new one, never a 200 home.

## Owner tasks to hand over (never mark them done)

- Search Console: a Domain property (DNS TXT), the sitemap submitted, URL inspection on the
  home and one inner page, the generative AI report monthly.
- Bing Webmaster Tools: import from Search Console; the AI Performance report.
- Profiles with the same name, descriptor, city and link: LinkedIn, GitHub, directories that
  matter in the field, a Google Business Profile only for a place customers visit.
- Related sites linking to each other (a founder's site and the company site).
- A baseline before a relaunch: indexed count, position for the brand plus descriptor, status
  codes of the old URLs.
