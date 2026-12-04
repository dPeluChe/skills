# Lift: a rule that keeps breaking becomes a check

A rule only written down is the weakest level. When the same rule breaks twice (two runs of
this skill, two PRs, two review comments), move it up one level and no further than needed.

## The ladder (lowest to highest)

1. **Written**: a line in CLAUDE.md or FLOW. Read once per session, forgotten under pressure.
2. **Reported**: this skill's catalog checks it and the report shows it.
3. **Warned**: a pre-commit hook or a flowkit audit prints it on every commit. Never blocks.
4. **Checked**: a lint rule, a test or a CI job fails when it breaks.
5. **Impossible**: the structure prevents it (a type, a wrapper every handler goes through, a
   generated file nobody edits).

Pick the lowest level that would have caught both breaks. A test that fails is better than a
hook that warns when the rule is objective; a warning is better than a failure when the rule
needs judgment (a split seam, a comment's value).

## Steps

1. Name the rule (catalog id or `REPO-n`) and the two or more breaks, with location.
2. Propose the check with its level and where it lives: an ESLint rule in the repo config, a
   test under `tests/`, a script in `scripts/` wired to the preship config, a `required_proofs`
   entry, a flowkit change (only for rules every repo shares).
3. **Prove it can see**: plant one violation, run the check, show it fails; remove the plant,
   show it passes. A check that never failed has not been shown to work.
4. Wait for confirmation, then add it on the current branch. Existing violations it reveals are
   fixed in the same change or listed as a task; the check does not ship with a blanket
   exception.
5. Exceptions need an end date and a reason (`.floor-guard-allow` style). An exception without
   a date is a rule nobody decided.

## Examples

| Rule broke twice | Lifted to |
|---|---|
| Actor id taken from function args (CS-11) | a wrapper every public handler uses, plus a test that lists public functions and fails on an actor argument |
| Env read outside the config module (CS-09) | `no-restricted-properties` for `process.env` outside `src/config` |
| Port drifting to the next free one (CS-16) | `strictPort: true` and a test that reads the config |
| Docs drifting from code (route to doctos) | a test that greps the documented names against the source |

## A bug that comes back

The same ladder applies to a bug, with a different trigger. Between "every fix gets a test"
(a suite nobody can maintain) and "no fix gets one" sits this rule:

- **Trigger**: the same failure fixed twice (same symptom or same root cause, two PRs or
  incidents), or a single fix in a class that is silent and costly (data loss, money, auth).
  A one-off bug gets fixed, not tested by default; say so and stop.
- **What to add**: a regression test that reproduces the original failure, proven like any
  check (fails with the fix reverted, passes with it). When a test is the wrong tool, a deeper
  verification instead: an assertion or invariant at the boundary, a type, a CI check, or a
  property test only when the input space is the problem.
- **Against saturation**: one test per failure class, not per occurrence; extend an existing
  test before adding a file; a test that has not failed in months and guards nothing current
  is a deletion candidate. Tests are code to maintain, so the proposal names that cost.
