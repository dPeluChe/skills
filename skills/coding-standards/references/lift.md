# Lift: a rule that keeps breaking becomes a check

A rule only written down is the weakest level. When the same rule breaks twice (two runs of
this skill, two PRs, two review comments), move it up one level and no further than needed.

## The ladder (lowest to highest)

1. **Written**: a line in CLAUDE.md or FLOW. Read once per session, forgotten under pressure.
2. **Reported**: this skill's catalog checks it and the report shows it.
3. **Warned**: a pre-commit hook, repokit or a flowkit audit prints it on every commit. Never blocks.
4. **Checked**: a lint rule, a test or a CI job fails when it breaks.
5. **Impossible**: the structure prevents it (a type, a wrapper every handler goes through, a
   generated file nobody edits).

Pick the lowest level that would have caught both breaks. A test that fails is better than a
hook that warns when the rule is objective; a warning is better than a failure when the rule
needs judgment (a split seam, a comment's value).

A bug is a break too. It lifts when the same failure was fixed twice, or once if it is silent
and costly (money, data loss, auth); a one-off bug gets a fix, no test. The check is a
regression test that fails without the fix (proved as in step 4), or a deeper check (boundary
assertion, type, CI check) when a test is the wrong tool. One test per failure class, not one
per fix, extending an existing test before adding a file; the proposal names its maintenance
cost. A test that has not failed in months and guards nothing current is a deletion candidate.

## Steps

1. Name the rule (catalog id or `REPO-n`) and the two or more breaks, with location.
2. Propose the check with its level and where it lives: an ESLint rule in the repo config, a
   test under `tests/`, a script in `scripts/` wired to the preship config, a `required_proofs`
   entry; in a repo with `.repokit.yml`, an entry in its `checks:`, so its hook and
   `repokit gate` run it. Only a rule every repo shares goes to the shared tool.
   **The message says how to fix it, not only what broke**: an agent acts on what it reads
   there. "File too long" sends it guessing; "712 lines, limit 500: split by responsibility
   (types, data access, UI)" does not.
3. Wait for confirmation, then add it on the current branch. Existing violations it reveals are
   fixed in the same change or listed as a task; the check does not ship with a blanket
   exception.
4. **Prove it can see**: plant one violation, run the check, show it fails; remove the plant,
   show it passes. A check that never failed has not been shown to work.
5. Exceptions need an end date and a reason (`allow:` in `.repokit.yml`, or a file like `.floor-guard-allow`). An exception without
   a date is a rule nobody decided.

## Examples

| Rule broke twice | Lifted to |
|---|---|
| Actor id taken from function args (CS-11) | a wrapper every public handler uses, plus a test that lists public functions and fails on an actor argument |
| Env read outside the config module (CS-09) | `no-restricted-properties` for `process.env` outside `src/config` |
| Port drifting to the next free one (CS-16) | `strictPort: true` and a test that reads the config |
| Docs drifting from code (route to doctos) | a test that greps the documented names against the source |

