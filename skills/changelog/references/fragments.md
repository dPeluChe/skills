# Fragments

## File

`changelog.d/<branch-slug>.md`, one per PR. `README.md` and files starting with `_` (a
template) are skipped by `flowkit changelog`. Create `changelog.d/README.md` the first time,
with three lines: what goes here, the front matter keys, "the release folds and deletes these".

```markdown
---
bump: minor            # omit for a patch; major only for a breaking change
important: security    # omit unless security | regression | data-loss | blocker
---
Reports export to CSV from the reports page. Large exports run in the background and arrive by
email.
```

No front matter at all is a patch with nothing important.

## The first sentence is the release note

It is read by someone who uses the product and did not see the PR.

| Instead of | Write |
|---|---|
| `feat(reports): add csv exporter service` | Reports export to CSV from the reports page. |
| Refactored the auth middleware | (no fragment: nobody outside the repo sees it) |
| Fixed bug #212 | Saving a draft no longer drops the last paragraph. |
| Bumped next to 16 | (no fragment, unless users see a change: then say what they see) |

- Present tense, the product as subject, one change per fragment.
- Details after the first sentence are allowed (a limit, a migration step, a flag to set).
- No PR or issue numbers in the text: the release reads them from git, and a number typed by
  hand is the one that ends up wrong.
- The repo's language for user-facing text (a Spanish product writes Spanish fragments).

## bump

- `patch` (default): fixes and small improvements.
- `minor`: a new capability a user can reach.
- `major`: something that used to work now needs the user to change something (an API,
  a config key, a removed feature). Below 1.0.0, a major fragment is the owner's call.

## important

Only when the release must reach users fast: `security`, `regression` (worked in the last
release, broken now), `data-loss`, `blocker`. It puts the line first in the release and tells
the owner not to wait for the next batch.

## Enforcing it: `flowkit changelog --branch`

A repo opts in with a `changelog_paths:` list in its `## preship config` block, one path prefix
per item, `"!prefix"` (quoted) to exclude, and `flowkit changelog --branch` in `checks:`:

```yaml
checks:
  - flowkit changelog --branch
changelog_paths:
  - src/
  - "!src/tests/"
```

The check compares the branch with the default branch (committed, staged and untracked
files). It fails when a file under those paths changed and no fragment did, unless a commit on
the branch carries a line `Changelog: none`, optionally with a reason (`Changelog: none (internal
refactor)`), for a change no user sees; the gate log echoes that line.
Without the key it passes with a note: nothing is required.
