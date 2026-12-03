# Changelog

What changes for the people who install these skills, flowkit and the hooks. Newest first.
Releases are tagged `vX.Y.Z`; hook pins use their own `hooks-vX.Y.Z` tags
([docs/GUIDES/RELEASE.md](./docs/GUIDES/RELEASE.md)).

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
