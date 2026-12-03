# Changelog

What changes for the people who install these skills, flowkit and the hooks. Newest first.
Releases are tagged `vX.Y.Z`; hook pins use their own `hooks-vX.Y.Z` tags
([docs/GUIDES/RELEASE.md](./docs/GUIDES/RELEASE.md)).

## [0.2.0] - 2026-12-03

### seo-review and flowkit

- New `flowkit seo-live <url>` runs the seo-review live checks (redirects, status codes, content types of robots, sitemap and llms.txt, X-Robots-Tag, other hosts, HSTS, trailing slash, social image, one host everywhere, a pass per search bot user agent) with curl, GET only and bounded in time. (#207)
- `flowkit seo-scan` prints the severity of each finding from the same table as the skill, flags hreflang sets without `x-default` or pointing at a host that cannot be a language version, flags hashed build assets in the JSON-LD logo and `og:image`, reads Bing's `ai-training` / `ai-grounding` metas and the robots.txt `__usage_ai-training` group as notes, and grades lab Core Web Vitals from a Lighthouse JSON already in the repo. (#207)
- `flowkit seo-scan` stops reporting false problems on valid sites and finds the indexing blockers it missed: odd JSON-LD and unexpected errors end as "not run" (exit 2), pages over 2 MB are read, `es-419` and other BCP 47 tags pass, `public/` of an unbuilt Vite or Next project is not taken as a build, robots.txt is resolved per bot as crawlers do (RFC 9309), and `robots` `none` and sitemap URLs that are blocked, on another host or not canonical are findings. (#204)
- seo-review grades every finding by a fixed severity per id, checks the live site with a pass per search bot user agent, and, for an app behind a login, only confirms noindex. It stops sending owners to ui-review for Core Web Vitals, orders the Search Console steps as they work (verify, fix on production, then submit), and keeps AI-search figures to the ones checked at their source. (#205)

### Releases

- Releases come with a CHANGELOG.md section and a `vX.Y.Z` tag. Pull requests add a fragment in `changelog.d/` instead of bumping VERSION, and `flowkit changelog --branch` fails a branch that changed a path under `changelog_paths:` with no fragment, unless a commit says `Changelog: none`. (#203)

### CI

- The hook suite runs on Linux in CI as well as macOS. (#206)

## [0.1.82] - 2026-12-03

First release with a changelog. It covers the state of the repo at this version, with the
latest round of pull requests in detail.

### Skills

- Fourteen skills ship as one plugin: kickoff, doctos, pm-tasks, standup, preship,
  deploy-doctor, coding-standards, changelog, design-guide, ui-review, humanize, deps-review,
  seo-review and grill.
- seo-review is new: it checks whether a landing can be found by search engines and cited by
  AI answer engines, measured with `flowkit seo-scan`. (#152, #197)
- preship, ui-review, kickoff, standup, deploy-doctor, deps-review and grill behave as their
  reviews asked: one evidence row per gate, verdicts that match their names, no install
  suggestions, journal entries appended on the same day. (#196)
- Every session loads less context: `FLOW_CLAUDE.md` is a third of its size and the longest
  skill bodies move their detail into references. (#199)

### flowkit

- `ui-scan`, `text-scan`, `prune`, `changelog` and `janitor` fixes: a failing rule is named
  instead of skipped, flags without a value exit 2, and tables print without `column`. (#194)

### Hooks and CI

- Consumer repos pin the hooks to a `hooks-v*` tag, so a merge reaches no repo until the owner
  promotes it; `flowkit upgrade --repin` moves the pin. (#201)
- The CI gate reads its config from the pull request's base, and a repo's own gitleaks config
  adds to the central rules instead of replacing them. (#202)
- The secret scan covers `docs/`, and the git guard closes the gaps found in review. (#195)
- Read-only evals catch shell writes, escaped quotes and `git -C`. (#198)
