# Release: folding fragments into the CHANGELOG

## Contents

- The section
- Lines
- Version in every place
- What the skill hands over
- Header grammars seen in the field

## The section

One new section at the top (under the unreleased heading when the repo keeps one), in the
repo's existing grammar. For a repo with no CHANGELOG yet, create `CHANGELOG.md` at the root:

```markdown
# Changelog

What changes for the people who use <product>. Newest first.

## [0.4.0] - 2026-01-15

- Reports export to CSV from the reports page. (#41)
```

A repo that ships continuously with no versions groups by month instead: `## 2026-01`, newest
first, one line per change with its date in bold (`- **2026-01-15** · text (#41)`).

## Lines

1. `important` fragments first, each with its flag in words ("Security: ..."). Entries
   already sitting under the unreleased heading join the same section.
2. Then the rest, grouped only when there are more than about six lines (Added / Changed /
   Fixed, or the repo's own groups).
3. Each line is the fragment's first sentence, optionally one more, ending with the PR from
   the `flowkit changelog` PR column: `(#41)`. A fragment whose PR reads `?` or `uncommitted`
   gets no number; never take one from the fragment's text.
4. Drop a line a later fragment in the same release undoes or replaces ("adds X" then
   "removes X"), and say which ones were dropped in the plan.
5. Never paste commit subjects; if a fragment reads like one, rewrite it for the reader and
   show the rewrite in the plan.

## Version in every place

The new version goes in every file that spells it, in the same commit as the section: the
manifest (`package.json`, `Cargo.toml`, `pyproject.toml`), `VERSION`, the lockfile's entry for
the package itself (`npm install --package-lock-only`, `cargo update -p <self>`), and any file
the repo's release guide lists. A version spelled in five places and changed in four is the
bug a release check exists for: grep the old version afterwards and show the remaining hits.

Fragments are deleted in that same commit (`git rm changelog.d/<each>.md`), so a fragment can
never be folded twice.

## What the skill hands over

The release commit (or release PR) goes through preship. Tags, `gh release`, promotion
(`main` to `prod`) and deploys follow the repo's own guide, which differ by repo: a
fast-forward push, a merge commit, a calver tag after verification. Name the next step from
that guide; do not run it.

## Header grammars seen in the field

Accept all of these when reading; write the one the file already uses.

| Grammar | Example |
|---|---|
| Keep a Changelog | `## [1.2.0] - 2026-01-15` |
| Comma | `## [1.2.0], 2026-01-15` |
| Bare with scope | `## 0.15.8, 2026-01-15 (workers and backend)` |
| Calver tag | `## v2026.01.15` (`.2` for a second one the same day) |
| Unreleased labels | `[Unreleased]`, `Sin publicar`, `[No publicado]` |
