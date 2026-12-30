# Step 2: quality pass, in full

**Simplify.** Invoke `/simplify` on the diff (the user's recurring "¿algo que
optimizar/mejorar?" formalized) only when the diff exceeds the `simplify` threshold (default
500 changed lines; `0` = every PR; `off` = never automatically). Below the threshold, run it only
on explicit request. Apply what it finds or record why not.

**If this step changed any file, rerun Step 1**: the evidence table describes the code that ships.

**Lint health on the diff (JS/TS/React repos).** With repokit, `lowered-bar` in `repokit gate`
already names the new suppressions and the rules turned off: read its lines and skip this
paragraph. Without it, run `flowkit lint-health` and read it against the DIFF, not the whole tree: a NEW blanket `eslint-disable` (no rule named), or a rule newly
turned `off`/`0` in the eslint config, is a finding; that is a gate the diff just switched off
(a false green). A **scoped, reasoned** disable the diff adds
(`/* eslint-disable <rule> -- why */`) is fine and never a finding. Pre-existing holes in
untouched files are advisory only; do not block the PR on them (note them for a task if worth
it). When a diff turns a rule off, `flowkit lint-health --measure '<rule>'` quantifies what that
now hides. The check never auto-fixes and never blocks a commit; it informs the report.

**Lockfile changed: prove the lint still reads every language.** Run `repokit doctor --lint`
(a repo with `.repokit.yml`) or `flowkit lint-health --canary`. If the diff touches a lockfile
(`package-lock.json`, `pnpm-lock.yaml`, `yarn.lock`, …), a dependency bump may have silently
shifted lint/typecheck coverage with no code change; an upgrade can unscope a preset and stop a
whole extension from being linted. Both plant a violation per extension and confirm the
gate still catches it (or surface a parse error). "Inconclusive" or exit 2 is "not run", never
a green. A green lint proves nothing if a dep bump
quietly stopped the linter from reaching those files.

**Tests in the diff (always).** Two checks, both from field failures, not theory. (1) Every
test the diff ADDS must fail when the thing it guards breaks: read the assertion, or flip the
fixture once and watch it go red. A check that only looks at an exit code, or greps a substring
that also matches the negative ("no leaks found" contains "leaks found"), passes forever and
proves nothing. (2) A `fix` commit with no test change is a finding unless the message says why
(no harness, not reproducible, covered by an existing test named there). The regression test is
what stops the same bug from shipping twice, and it tends to pay for itself within a PR.

**Refactor: a blind before/after comparison.** Applies when the diff moves or rewrites logic
that should keep doing the same (the PR or the user calls it a refactor, or it reads as one) and
is not trivial: it touches conditions, loops, error handling, ordering, rounding or defaults in
more than one place. A rename, a file moved without edits, formatting, and a change meant to
alter behavior do not need it. Existing tests can pass while a case nobody tests changed, and
the session that wrote the change is a poor judge of it. So give a new subagent only the code
before (`git show <base>:<file>`), the code after and their callers; not the commit message, the
PR text or your conclusion. Ask it for every observable difference, function by function: inputs,
outputs, errors, side effects, order, each with an input that shows it. Run the ones that can be
run. List every difference in the report and let the person say which ones are meant: do not fix
or commit them on your own, and the PR text names the ones that stay. The evidence table gets the
result in its "Refactor" row; with no new agent available the row says "not verified" and why,
never "same behavior".

**Comment hygiene (always, regardless of the simplify threshold).** Scan the diff for comment
blocks longer than ~3 lines that narrate the logic. Reduce each to a terse WHY reference; if
the explanation is worth keeping, move it to the repo's docs/ and leave a one-line pointer in
the code (route to `/doctos` when the content is large enough to need placement).

**Language: code in English (always).** English is the codebase's base language. Read the diff
for **file names, identifiers (functions, variables) and comments** the change introduces in
another language (`calcularFactura` becomes `computeInvoice`, a Spanish comment becomes English
and terse). This is a **judgment call, not a grep**: domain terms, proper nouns and established
names in the repo are fine; the target is NEW code drifting off English. Flag it in the report;
never rewrite someone's code silently.
