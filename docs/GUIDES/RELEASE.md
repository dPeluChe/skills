# Release: fragments, CHANGELOG, VERSION and tags

This repo follows its own `changelog` skill. Pull requests never edit `VERSION`: two open PRs
that both bump it always conflict, and the number says nothing about what changed. The version
is cut once, at release time.

## In every pull request

- A PR that changes what users install (`bin/`, `scripts/`, `hooks/`, `.lefthook/`, `skills/`;
  `scripts/tests/` excepted) adds one fragment: `changelog.d/<branch-slug>.md`. The format is in
  [`changelog.d/README.md`](../../changelog.d/README.md) and the skill's
  `references/fragments.md`: the first sentence is the release note, `bump: minor` for a new
  capability, nothing for a patch.
- A change nobody outside the repo notices (a refactor, a test, CI) gets no fragment; one of
  its commits carries a line `Changelog: none` instead.
- The gate enforces it: `bash scripts/fragment-check.sh` is a `checks:` entry in the preship
  config of `CLAUDE.md`, so `flowkit gate` and the CI gate fail a PR that touches those paths
  with neither a fragment nor the opt-out line.
- `VERSION`, `CHANGELOG.md` and released sections stay as they are.

## Cutting a release (owner)

1. On a branch, ask the agent for a release ("corta la version"): the changelog skill runs
   `flowkit changelog`, which lists the fragments with the PR each came from (read from git),
   the last release and the next version (the highest `bump` wins).
2. The skill folds the fragments into one new section at the top of `CHANGELOG.md`
   (`## [X.Y.Z] - YYYY-MM-DD`), writes `X.Y.Z` to `VERSION` and deletes the folded fragments,
   all in one commit. `flowkit version` reads `VERSION`, so that is the only place to bump.
3. The release PR goes through preship like any other and merges.
4. The owner tags the merge commit and pushes the tag:

   ```bash
   git checkout main && git pull
   git tag -a vX.Y.Z -m "vX.Y.Z" && git push origin vX.Y.Z
   ```

Agents never create or push tags. `flowkit changelog` exits 1 when `VERSION` names a version
with no section in `CHANGELOG.md`, which catches a bump made by hand.

## Release tags and hooks tags

Two tag families, independent of each other:

| Tag | Marks | Who reads it |
|---|---|---|
| `vX.Y.Z` | a release of the whole repo, with its `CHANGELOG.md` section | people installing the skills and flowkit |
| `hooks-vX.Y.Z` | a hooks config that consumer repos may pin ([HOOKS.md](./HOOKS.md), "Pinning and promotion") | `flowkit hooks` and `flowkit upgrade --repin` |

`flowkit` only looks at `hooks-v*` tags when it pins hooks, so a release tag never moves a
consumer repo. The numbers do not have to match. When a release contains changes to `hooks/` or
`.lefthook/` that consumers should get, the owner also tags that same commit `hooks-vX.Y.Z`
with the next hooks number, and the release's section says the hooks moved. A release without
hook changes gets no hooks tag.
