# AI search: what the evidence supports

Reviewed: 2026-12. Re-check every six months: vendors change bot names and controls often.

## What the vendors say

- **Google**: AI Overviews and AI Mode run on the Search index and ranking systems; "AEO"
  and "GEO" are SEO. A page needs to be indexed and eligible for a snippet, and the site not
  excluded in Search Console's generative AI control. llms.txt, AI text files, chunking,
  writing for AI and special schema are not needed; Search ignores them.
  developers.google.com/search/docs/fundamentals/ai-optimization-guide
- **Controls**: `nosnippet` and `max-snippet` also limit AI Overviews and AI Mode input;
  `noindex` removes the page from both. `Google-Extended` limits training and grounding for
  Google's other generative AI products and is not a Search or ranking signal.
  developers.google.com/search/docs/fundamentals/gen-ai-controls
- **Bing**: Copilot grounds on the Bing index. Page-level preferences go in a meta tag or
  header for Bingbot: `<meta name="Bingbot" content="ai-training:disallow">` (no training),
  `ai-grounding:disallow` (the page does not inform generated answers, the Bing analog of
  `nosnippet` for AI), and `ai-grounding:disallowextended` (grounding only in Microsoft's own
  AI experiences, not third-party grounding services); `X-Robots-Tag: Bingbot: ...` works the
  same. They do not change regular Bing results. A page-level training preference overrides
  robots.txt.
  blogs.bing.com/search/2026/10/your-content-your-choice-clearer-preferences-for-training-and-grounding/
- **Shared training preference in robots.txt**: a group `User-Agent: __usage_ai-training`
  with `Disallow: /` (or a path) says "do not train on this", for every vendor that adopts
  it. Bing adopts it; Google says it intends to. It is not a bot and not a search control:
  report it as a note (the owner's training choice), never as a blocked search bot.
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
training row (and may add the `__usage_ai-training` group). Cloudflare and other WAFs can
block these bots without anyone noticing: `live.md` L-10 tests it.

## What measured studies found

Only figures checked at their source are kept; quote them as "reported by", never as numbers
to promise.

- **Concrete facts get quoted.** Adding statistics, cited sources and quotations raised
  visibility in generative answers by up to about 40% in the GEO benchmark (Aggarwal et al.,
  KDD 2024, arxiv.org/abs/2311.09735); keyword stuffing did not help. Directional, not a
  multiplier.
- **Ranking helps, it does not decide.** About 38% of the URLs cited in AI Overviews also
  ranked in the organic top 10 for the same query, down from 76% in an earlier sample
  (Ahrefs, ahrefs.com/blog/ai-overview-citations-top-10/). Being indexed and ranking still
  matter; they are not the whole path.
- **JSON-LD does not move citations.** 1,885 pages that added JSON-LD, against matched
  controls, showed no meaningful change in AI Mode or ChatGPT citations and a small drop in
  AI Overviews (Ahrefs, ahrefs.com/blog/schema-ai-citations/). The same post reports a
  searchVIU test where the AI assistants it tried read only visible HTML when fetching. It
  still earns rich results and ties the entity together.
- **llms.txt is barely read.** About 97% of the llms.txt files on some 137,000 domains got
  no request in a month (Ahrefs, ahrefs.com/blog/llmstxt-study/); across about 300,000
  domains its presence showed no link to AI citations (SE Ranking,
  seranking.com/blog/llms-txt/). Keep it as a cheap optional file: an absent one is never a
  finding; a broken one is polish.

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

FAQPage and HowTo are no longer in Google's search gallery: no rich result, no Search
benefit. developers.google.com/search/docs/appearance/structured-data/search-gallery

## Dated changes (re-check every six months)

- Bing honors the `ai-training` / `ai-grounding` preferences from 2027-02-01, and stops
  reading `NOARCHIVE` / `NOCACHE` as AI preferences after 2027-03-01.
- Google targets early 2027 for the `__usage_ai-training` robots.txt group
  (developers.google.com/search/docs/fundamentals/gen-ai-controls).
