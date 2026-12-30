# BLUEPRINT and WORKSPACE

What `flowkit ios-compare` cannot decide: which way each difference should go. A template exists
so that the next app starts with what the last ones had to learn; sibling apps drift apart one
fix at a time. Each judgment row takes a `J-<slug>` id like the rest.

## Contents

- Reading the comparison
- Direction of each difference
- Conventions and enforcement
- What the template should carry
- Duplication across apps
- Report

## Reading the comparison

- The app name is normalized to `<App>` in paths and contents, so `Packages/NotesCore/...`
  and `Packages/TasksCore/...` compare as one file.
- A candidate is a difference, not a defect. Read both sides before a row: the template copy and
  the app copy, or the two app copies.
- Exit 2 with "not run for <app>": the scan could not read that app, and the rest was compared
  without it. Say so in the report; an app left out is never "no differences".
- Repos the owner did not name are out of scope. Never clone or fetch one.

## Direction of each difference

| Finding | Usually means | Ask |
|---|---|---|
| IOS-23 two apps added it | The template is behind | Is it product-specific? Then it stays in the apps |
| IOS-27 an app lacks it | The app lost it or never took it | Was it removed on purpose (a commit says so)? |
| IOS-24 inherited | One fix in the template, then each app | Has an app already fixed it in a different way? Prefer that fix upstream |
| IOS-26 fixed in one app | Port the fix | Is the sibling's file the same feature, or did it drop the code? |
| IOS-25 identical in apps | Shared code with no home | A shared package when it changes together; the template when it is starting code |

## Conventions and enforcement

- A rule nothing runs is a wish. For each IOS-22 row say what would enforce it: a lint rule
  (`.swift-format`, SwiftLint), a hook, a CI step, a build setting, or `flowkit ios-scan`.
- Rules the scan has no check for (accessibility identifiers, comments that say why, branch
  protection) are judged by hand: say whether anything runs them, and how you checked.
- The conventions file itself: the apps keep `docs/CONVENTIONS.md`; a template without one makes
  each clone write its own (IOS-23 shows it).
- A gate is trusted only after it was seen failing on a planted violation; a hook that never
  failed is a row.

## What the template should carry

- What every app had to add: conventions, CI steps, secret-scan baselines, cleanup scripts,
  device-test checklists.
- Fixes to findings the template still has (IOS-24): a template bug is copied into every app.
- Nothing product-specific: a model export or a domain script stays in its app.

## Duplication across apps

- Identical files in two apps and not in the template drift as soon as one changes. Name the
  home (template or package) and the order: move, then delete the copies.
- Near-duplicates (same file, small edits) are judgment rows: diff them and say which edits are
  fixes the others lack.

## Report

Save it in the repo the comparison ran from (`.ios-review/<YYMMDD>-<slug>-<NN>.md`), list every
repo compared and its commit, group rows by direction (template gains, apps catch up, shared
package), and keep the Built and Tested line: nothing here was built.
