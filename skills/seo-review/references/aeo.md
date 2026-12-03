# AI search: what the evidence supports

Reviewed: 2026-12. Re-check every six months: vendors change bot names and controls often.

## What the vendors say

- **Google**: AI Overviews and AI Mode run on the Search index and ranking systems; "AEO"
  and "GEO" are SEO. A page needs to be indexed and eligible for a snippet, and the site not
  excluded in Search Console's generative AI control. llms.txt, AI text files, chunking,
  writing for AI and special schema are not needed; Search ignores them.
  developers.google.com/search/docs/fundamentals/ai-optimization-guide
- **Controls**: `nosnippet` and `max-snippet` also limit AI Overviews input; `noindex`
  removes the page from both. `Google-Extended` only governs Gemini training and grounding,
  never Search. developers.google.com/search/docs/fundamentals/gen-ai-controls
- **Bing**: Copilot grounds on the Bing index. New page-level preferences
  `<meta name="Bingbot" content="ai-training:disallow">` and `ai-grounding:...` are honored
  from 2027-02-01 and replace NOARCHIVE/NOCACHE as AI signals after 2027-03-01; they do not
  change regular Bing results. blogs.bing.com/search/2026/10/your-content-your-choice-clearer-preferences-for-training-and-grounding/
- **OpenAI**: ChatGPT search inclusion is controlled by OAI-SearchBot; GPTBot is training
  only. developers.openai.com/api/docs/bots

## AI crawlers

| Token | Job | Blocking it |
|---|---|---|
| Googlebot | Search, AI Overviews, AI Mode | removes the site from all of them |
| Bingbot | Bing and Copilot grounding | use Bing's AI preference tags instead |
| OAI-SearchBot | ChatGPT search | no ChatGPT search answers |
| Claude-SearchBot | Claude search | fewer and worse Claude answers |
| PerplexityBot | Perplexity results (not training) | not shown in Perplexity |
| Applebot | Siri, Spotlight, Safari | not shown there |
| GPTBot, ClaudeBot, Google-Extended, Applebot-Extended, CCBot | model training | training opt-out; search unaffected |
| ChatGPT-User, Claude-User, Perplexity-User | fetches a person asked for | may ignore robots.txt |

A site that wants AI visibility but no training allows the first six and disallows the
training row. Cloudflare and other WAFs can block these bots without anyone noticing: check
the zone's bot rules when a bot reports it cannot reach the site.

## What measured studies found

- **Concrete facts get quoted.** Adding specific statistics, cited sources and quotations
  raised visibility in generative answers by up to about 40% in the GEO benchmark (Aggarwal
  et al., KDD 2024, arxiv.org/abs/2311.09735); keyword stuffing did not help. Directional,
  not a multiplier.
- **Ranking still gates citations.** A large share of URLs cited in AI Overviews also rank
  in the organic top 10 (Ahrefs, 2025 to 2026).
- **Title, URL and description filter first.** ChatGPT search drops many retrieved pages
  from those three alone before reading them (Ahrefs and AirOps retrieval studies).
- **JSON-LD does not move citations.** A controlled test of 1,885 pages that added schema
  against 4,000 controls found changes within noise; facts present only in JSON-LD were
  missed by ChatGPT, Claude and Perplexity (Ahrefs, Aug 2025 to Mar 2026). It still earns
  rich results and ties the entity together.
- **llms.txt is not read.** 97% of 137,000 domains with one logged zero requests in a month
  (Ahrefs); no relation to citations across 300,000 domains (SE Ranking). Keep it as a
  cheap optional file on a landing, never as a finding.
- **Third parties carry the brand.** A large share of brand citations come from reviews,
  forums, directories and profiles, not the brand's own site: owner tasks, not code.

Exact post URLs for the Ahrefs, AirOps and SE Ranking figures were not verified: quote them
as "reported by", not as numbers to promise.

## Structured data still worth it (rich results and entity)

| Type | Required | Notes |
|---|---|---|
| Organization | none | name, url, logo, sameAs on the home or about page only |
| WebSite | name, url | home page; sets the site name in results |
| ProfilePage | mainEntity with name | a page about one person or organization tied to the site |
| BreadcrumbList | 2+ items with position, name, item | inner pages |
| Article / BlogPosting | none | headline, image, datePublished and dateModified with timezone, author |
| SoftwareApplication | name, offers.price, aggregateRating or review | no real rating, no rich result; never invent one |
| Product | name plus review, aggregateRating or offers | |
| LocalBusiness | name, address | only for a place customers visit |

FAQPage stopped showing on 2026-05-07; HowTo and the sitelinks search box are gone too.
developers.google.com/search/docs/appearance/structured-data/search-gallery
