# Delivery: filing the review for a developer

Only when the owner asks for it; otherwise the saved report is the delivery. The
`.seo-review/*.md` report stays the source: issues are a view of it, not a second set of
facts. File issues in the site's repo, not a code PR, unless the owner asked for a PR.

- **One corrections issue per site.** Every `blocks` and `weakens` row as one checklist item
  with its evidence (URL, header line or quoted text), what to change, and an acceptance
  check (often a `curl` line). Sorted by severity, then by pages touched. Say impact and
  effort when they are plain; never invent traffic numbers to justify the order.
- **A separate improvements issue.** Polish rows and net-new work (new pages, keywords,
  content for answer engines, an optional `llms.txt`). Never mixed into the corrections.
- **Owner tasks stay out of the developer's checklist.** Search Console, DNS, CDN redirects
  and profiles go in the report and, when useful, a short "After merge (owner)" section,
  with the order from `judgment.md`: fixes on production, then sitemap and indexing.
- **The repo's language.** Write the issues in the language the team already uses in that
  repo; the in-chat report can stay in the conversation's language.
- **Open PRs first.** If an open PR already touches the same files, say so in the issue and
  do not start a conflicting change until it lands or the owner says otherwise.

A corrections item, abbreviated:

```
- [ ] SEO-06 (weakens) /pricing: canonical is relative (`<link rel="canonical" href="/pricing">`).
      Change: absolute URL from the site config (`https://www.example.com/pricing`).
      Check: `curl -s https://www.example.com/pricing | grep -o 'rel="canonical"[^>]*'`
      shows the absolute URL.
```
