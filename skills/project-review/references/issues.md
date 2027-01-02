# Issues: every valid observation, grouped, reconciled, routed safely

## Contents

- The rule: every valid observation is covered
- What the owner asked for wins
- Grouping
- Issue template
- Labels
- Where each issue goes
- Group index issue
- Reconcile before finishing
- Publishing

## The rule: every valid observation is covered

Every valid observation, minor ones included, ends in an issue. For this skill that overrides a
contributing guide's "leave nitpicks out": a small observation is cheap to file, and unfiled it
is lost. The only omissions are:

- a **verified false positive** (the code or a documented decision shows it is correct), and
- a **full duplicate** of an open or closed issue, PR or backlog item.

A **partial duplicate** gets an issue for the part that is left, linking the existing item. A
problem described in an earlier report or a doc, with no issue or backlog key, is one of these:
cite the document and file the key and the fix.
Everything omitted is listed with its reason in the report ("Omitted"). Observations that
overstate are downgraded, not dropped.

## What the owner asked for wins

An explicit instruction about the output path, the format, the grouping or which repo gets each issue
wins over the defaults here and in `report.md`. Say it in one line of the report's Output, naming what it
replaced: `Format: as requested, overriding issues.md grouping`. One thing it never
changes: a security finding of a public repo is not filed in public, whatever the instruction says ("file
everything in the repo it is from") and also when the owner confirms that finding by name. The owner can name
another private place for it. To make it public, the owner publishes the advisory.

## Grouping

One issue per problem. Group observations only when they share one fix (same file, same
change), and then the issue holds a checklist where **each observation is its own line** with
its own file:line, so none disappears into a summary. Observations that need different fixes
stay separate, except P3 ones: all the P3 of one repo and area go in one issue, one checklist
line each. Twenty issues of one line bury the P1 that matters.
Prefer an issue to a PR when the change needs an owner decision or conflicts with an open PR.
A small PR only when the owner asked for one.

## Issue template

A target repo with its own issue format (`.github/ISSUE_TEMPLATE/`, a contributing guide) gets
that format; this template is for the rest. Title: `<area or repo>: <problem>`. Language: the one
the target repo's docs ask for, then the one its last issues use, then the owner's. The report's
language does not decide it: a report in Spanish can have drafts in English. When a repo's issues mix
languages, the one most of them use; no issues and no docs that settle it, ask once for all the repos.
Docs in one language and code in another: the issue follows the docs, and identifiers stay as they are. The headings
are in that language too. In Spanish: Contexto, Evidencia, Impacto, Propuesta, Criterios de
aceptación, Prioridad.

```text
## Context
<repo, area, which flow; permalinks at the pinned SHA: .../blob/<sha>/<path>#L<a>-L<b>>

## Evidence
- `<file:line>`: <what the code does, quoted or measured>
- <for a grouped issue: one line per observation>
Verified: ran | read
Finding: F-01 <or one id per checklist line>

## Impact
<who is hurt, under what conditions, how bad>

## Proposal
<the smallest change that fixes it; options when the owner must decide>

## Acceptance criteria
- [ ] <observable, testable: a test, a command and its output, a file that exists>

## Priority
P0 | P1 | P2 | P3, and why

## Labels
<type, priority, area, review label>

_<Perspective> review <date>, at `<sha7>`._
```

A grouped P3 issue in this format can be shorter: Context in one line, the checklist with the
change each line needs, and the labels. A target repo's own format keeps all its sections.

Acceptance criteria are checkable by someone who was not there. Quote evidence, but redact
secrets fully: write `[REDACTED]` and name the kind and location, never any characters of the
value (no first 4 or last 4). Private data from a private repo (names, paths, customer data,
internal URLs) does not go in a public issue either; this matters for cross-repo findings.

## Labels

Use the target repo's existing labels. Where the repo has no scheme, propose: a type
(`bug`, `enhancement`, `documentation`), a priority (`P0` to `P3`), an `area:<name>` and a review
label `revision-YYYY-MM-DD`. A missing label is created only when publishing is authorized
(the owner's repo has its own color scheme: follow it); otherwise list the labels needed in the
report. Never create labels in a repo the owner did not name.

## Where each issue goes

| Finding | Repo visibility | Destination |
|---|---|---|
| Not security | public or private | the repo where the analyzed code lives |
| Security | private | the repo where the analyzed code lives |
| Security | **public** | a draft security advisory of that same repo, never an issue |
| Cross-repo | any | the repo where the main fix is needed, by the rows above, naming the change the other repos need |

All of it only when the owner authorized filing. A cross-repo issue in a public repo describes its own side
and says "a companion change is needed", with no name or path of a private repo.

A draft advisory is seen only by the repo's administrators, its security managers, custom roles with
permission over advisories and the collaborators added to it. Open it from the repo's Security tab, or with `gh api -X POST
repos/<owner>/<repo>/security-advisories --input <file>` (`summary`, `description` and
`vulnerabilities` are required, and it takes an administrator, a security manager or a custom role that can create
advisories). A finding in an app and not in a
package is `"vulnerabilities": [{"package": {"ecosystem": "other", "name": "<repo>"}}]`. Read it back: its
`state` has to be `draft`. Publishing it, or asking for a CVE, is the owner's.

Security means: a vulnerability, an exposed or weak secret, an auth or authorization gap, an
exploit path, anything that helps an attacker. When unsure, treat it as security. The one
exception is a finding that is already public word for word: the same gap, the same way in and the
same impact, in the project's own docs or issues. A README that admits limited auth coverage does
not make public the route that you found without it.

Leaks happen around the issue, not only inside it. A finding kept private must not appear in:

- a **public index issue** (only the number: "N private advisories", no titles, no file names, no links);
- a **public comment**, a code comment, a commit message or a **PR description**;
- a **cross-reference** such as `org/private-repo#12` written in a public place: the reference
  text itself discloses that the issue exists and where;
- a public issue's labels or title (`security`, "token leak" in a title is the finding).

Cross-repo groups with both kinds of finding get two index issues: a private one with everything
and a public one with the non-security part only.

If the advisory cannot be opened (no token, no permission, advisories turned off): do not fall back to
a public issue. Keep the draft in `.project-review/` or the folder the owner chose, mark it "private, not filed", and tell the
owner which findings are waiting and why.
If that folder sits in a public working tree and is not ignored, say so, do not stage it,
and exclude it through `.git/info/exclude` (never by editing the repo's `.gitignore`) or move it
outside the clone.

## Group index issue

One index issue links every finding, titled `Revisión <perspectiva> <fecha>: índice de hallazgos`
(or the repo language's equivalent), with: `Resumen` (verdict, counts, and the reviewed repos with their pinned SHAs as `repo @ sha7`, which
the follow-up uses as its baseline), the findings as a
checklist grouped by priority (each line a link to its issue), `Qué se corrió`, `Qué no se
corrió`, and `Fuera de alcance` when there is any. It carries the review label and no priority
label. It goes in the workspace repo; when that repo is public the index lists only the
non-security findings and the number of private advisories, and a private index holds
the full list. A public index also leaves private repositories out of the reviewed list (names
and SHAs); the private index lists them all.

## Reconcile before finishing

Before the final reply, put report and drafts side by side and prove nothing was lost:

1. Every finding of the report is in exactly one draft, and every draft names findings that
   exist. Counts alone hide one that is missing beside one that is twice, so compare the ids:
   `grep -oE '^### F-[0-9]+' <report>` against the `Finding:` ids of all the drafts, private ones
   included, with `sort | uniq -c`. Section 12 of the report says the result.
2. A checklist line in a grouped issue carries its finding's id.
3. Every omission is in "Omitted" with a reason and an existing item or a code reference.
4. Counts match: findings by priority in the report, in the index, and in the drafts.
5. No public draft describes a private finding (search for its slug and for what fails; the
   same file can have a finding of each kind, so its name alone is not a leak).

If any check fails, fix the drafts, not the check.

## Publishing

Only when the owner said to file them or a standing assignment covers it. Verify each
destination's visibility (`gh repo view --json visibility`) right before publishing, not from
the inventory. Show the list of what will be filed and where; if the
owner's instruction already named the places, proceed. File with `gh issue create` in the
destinations above, record each issue number in the report, never edit or close other people's
issues, never comment on someone else's PR, never assign or mention people. If the owner only
asked for analysis, stop at the saved drafts and say "drafts saved, nothing published".
