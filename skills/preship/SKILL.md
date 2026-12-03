---
name: preship
description: >
  Mechanical gates BEFORE a PR with verifiable evidence: repo/branch identity, only the
  intended files, lint 0 warnings, build/tests, LOC, secret scan, quality pass, bookkeeping, and
  an evidence table (command + output). Then hands off to Claude Code's built-in /ship where it
  exists (it runs none of the repo's gates and its watch pushes with hooks off); elsewhere it
  opens the PR on the current branch and merges per policy. Trigger from informal prose and
  typos: "valida lint y build", "preship", "listo para merge?", "haz pr merge", "cierra este pr",
  "cerremos los prs", "hagamos elmerge", "valida y haz el pr", "haz commit y pr". Request-only:
  fire only when the user asks to validate or close work as a PR, never just because work
  finished (offer standup). standup closes a session; preship closes one PR cycle.
allowed-tools: Read, Glob, Grep, Bash, Edit, Write, Skill
---

# Preship: gates and evidence before the PR

Turns the user's dictated ritual (lint → build → review → PR → merge → bookkeeping) into one
mechanical flow. Every "done" claim carries its command and output; the report kills the
"¿seguro? ¿ya todo?" round-trips.

## Why this exists

Corpus evidence (~250 sessions): the same ritual dictated in prose 5-8 messages per cycle,
dozens of times; regressions shipped by skipping pre-push validation; branches created without
being asked; PRs merged (or left open) against the user's standing instruction for that repo;
real secrets (PATs, DB passwords, cloud keys) pasted into diffs and chats.

## Preship and the built-in /ship

Claude Code (CLI 2.1.330+) ships its own `/ship`: it commits ALL uncommitted files, pushes, opens
the PR, reviews it with `/code-review`, then **watches** it (fixes failing checks, answers review
threads, merges the base in) until you merge. It reserves the names `ship`, `ship-local` and
`steward`, which is why this skill is `preship`. It is a good PR driver and runs none of the
repo's own gates: lint 0 warnings, the real typecheck, required proofs, LOC, the evidence table.
And during a watch it pushes with `core.hooksPath=/dev/null`, so the repo's pre-push hooks do
not run on its fix commits.

The split: **preship decides whether the change is fit to ship; `/ship` drives the PR.**

- **Handoff (default when available)**: CLI session, repo on GitHub, user wants the review and
  the watch. Preship runs Steps 0-3, prints the evidence table, and tells the user to type
  `/ship` (a built-in command the user runs, not one preship invokes). Before handing off, the
  tree must hold only the intended files: `/ship` commits everything, new files included.
- **Before the merge, re-gate**: if the watch pushed commits, they skipped the hooks. Run
  `flowkit gate` on the final head (or confirm the CI gate is green) before the user merges.
  `flowkit hooks` stamps `.claude/skills/steward/SKILL.md` so the watch runs it before each push.
- **Self-driven (fallback)**: no built-in `/ship` (cloud session, other host, older CLI,
  disabled by policy) or the user asked preship to merge ("haz pr merge"). Preship runs Steps
  4-6 itself under the repo's `merge_policy`.
- `.claude/skills/steward/SKILL.md` is read by the built-in watch, not by preship.

## Step 0: Identity gate (before anything else)

The workspaces bundle several repos in one tree (e.g. a `workspace/` dir may contain several
child repos and be a git repo itself). The shell may reset cwd between commands.
Verify, and re-verify after any `cd`:

```bash
pwd && git rev-parse --show-toplevel   # am I in the repo I think I'm in?
git remote get-url origin              # does origin match the intended project?
git branch --show-current              # on the branch I think I'm on?
```

- If the git root is the WORKSPACE root but the work targets a child repo → cd into the child
  repo and re-verify. Never commit to the workspace root unless that IS the task.
- **On a protected default branch** (or one the repo's flow says ships through PRs): STOP before
  committing. Show what is on it (`git log --oneline origin/<base>..HEAD` and `git status
  --short`), propose a branch name, and create it only on the user's OK; then carry the
  stranded commits and the uncommitted work there. This is the one case where preship proposes
  a branch, and Step 4 follows the same rule.
- Use absolute paths or `cd <repo> && ...` in every command. One compound command = one cwd.

## Config per repo (read from CLAUDE.md, fail loud on gaps)

Read the repo's CLAUDE.md for a `## preship config` block. The legacy `## ship config` heading
is read the same way (repos wired before the rename); flowkit stamps the new one. **Canonical
format** (one schema so every repo writes it the same way; without it the skill falls back to
detect-and-confirm):

```yaml
# preship config
lint: npm run lint
build: NEXT_BUILD_DIR=.next-ci npm run build   # isolated variants welcome
test: npm run test                              # omit if none
merge_policy: auto                              # auto | ask (default ask)
checks:                                         # extra cheap gates, run after typecheck
  - flowkit docs-health
required_proofs:
  - when: "convex/mcp*"                         # glob over touched files
    run: node scripts/mcp-smoke.mjs             # must exit 0 before merge
loc_limit: 500
simplify: 500   # run /simplify only if changed LOC > N (off = only on request)
reviewer: <github-handle>                       # team repos only
release_prefix: "STAGING RELEASE:|PROD RELEASE:" # only where applicable
branch_cleanup: delete                          # delete | keep | ask
deploy_check: curl -fsS https://app.example/version   # optional shell command: what runs
hooks_skip:                                     # conscious git-hook gaps (flowkit verify
  pre-push: "CI runs the same lint on every push"  # reports ok-skipped instead of failing)
```

Key semantics, with defaults only where safe:

- `lint` / `build` / `test` / `typecheck` commands, **no safe default**: if absent, detect from
  manifest scripts and CONFIRM with the user once; never guess silently. Respect overrides like
  isolated build dirs (e.g. `NEXT_BUILD_DIR=.next-ci npm run build`; a normal build there kills
  the user's running dev server). **A gate that passes without validating anything is a FALSE
  GREEN, worse than no gate.** The classic trap: `npx tsc --noEmit` against a root `tsconfig.json`
  that is a project-references stub (`"files": []` + `"references"`) checks NOTHING and exits 0;
  the real command is `tsc --noEmit -p tsconfig.app.json`. Worse, `tsc -b` and the framework
  build only cover *referenced* projects; a sibling dir with its own tsconfig that the root
  doesn't reference (`convex/`, `functions/`, `workers/`) is checked by none of them, so the
  repo ships green with that code broken (it surfaces only at deploy). Chain a `-p` per
  unreferenced sibling: `tsc -b --noEmit && tsc --noEmit -p convex/tsconfig.json`. When first
  wiring a repo's `typecheck:` (or any gate), confirm it FAILS on a real error in EACH area
  before trusting its green; a check you have never seen go red has not been verified.
- `merge_policy: auto | ask`, default **ask**. `auto` = merge immediately once ALL gates and
  required proofs pass (the user's standing instruction in some solo repos: "no dejes los prs
  abiertos"). `ask` = draft → show exactly what will run → explicit OK → execute. Team repos and
  supervised flows are `ask` even if the session feels fluid.
  **Scope honesty**: merge_policy binds ONLY preship when invoked; nothing stops a web
  merge or `gh pr merge` outside it. It is the reminder, not the lock. The lock is server-side
  branch protection (Settings → Branches → require PR + approval); recommend it once per
  supervised repo. Enforcement scale in one line:
  memory < tool-read config < server-side protection < compiler invariant.
- `checks`: a list of extra commands, each must exit 0 (docs-health, an env drift script, a
  task-key check). `flowkit gate` runs them after lint and typecheck, CI included.
- `required_proofs`: per-repo/per-area field tests that must pass BEFORE merge regardless of
  policy (e.g. "convex/mcp* touched → run scripts/mcp-smoke.mjs, exit 0"). Heavier flows declare
  heavier proofs; a green build is not proof that the feature works. `flowkit gate --full` (or
  `--proofs`) runs each one whose `when` glob matches a file changed on the branch or in the
  working tree; a proof without `when` always runs.
- `loc_limit` (default 500) · `simplify` (default 500; `off` = only on request) ·
  `reviewer` (team repos) · `release_prefix` rules ·
  `branch_cleanup: delete | keep | ask` (default ask) · `deploy_check` (optional; Step 6 and
  deploy-doctor read it).
- `hooks_skip`: nested map of git hooks this repo consciously does not run, with the reason
  (`flowkit hooks --verify` reports them as ok-skipped instead of failing forever). The
  one-line `hooks_skip: pre-push: "reason"` form is also accepted.

## Step 1: Pre-gates (mechanical; any failure = stop with report)

`flowkit gate --full` runs the secret scan over the branch's commits plus lint, typecheck, the
`checks:` list, build, test and the matching `required_proofs` in one command, every step even
after a red one; use it when flowkit is installed and read its lines into the evidence table
(a `-` line is a step that did not apply, never a green). The checks below are what it must cover.

1. **Lint**: repo's lint command, 0 errors AND 0 warnings; no new `eslint-disable` (or
   equivalent) introduced by the diff. Run `flowkit floor-guard` when flowkit is installed:
   exit 1 means the diff lowers the bar (suppressions, `any`, skipped or deleted tests, lowered
   thresholds, softened CI); fix it or add a dated exception with a reason to
   `.floor-guard-allow`. Exit 2 means it did not run: say so, never count it as green.
2. **Build/tests**: repo's commands, exit 0. Use the configured isolated variant when declared.
   **A gate command must run in a FRESH CLONE.** If it needs a file that does not travel with
   the repo, it is not a gate, it is a local ritual: it passes on the machine that already has
   the file and fails for everyone else, including CI. Field case: `build: docker compose
   config -q` failed because `compose.yaml` requires a `.env` that is correctly gitignored, so
   validating meant hand-copying the template first. Fix the command, not the clone: point it
   at the committed template (`--env-file env.ejemplo`), or make the missing input explicit and
   fail with that message. When you hit one, say so and propose the corrected line for the
   repo's `## preship config` instead of silently working around it.
   **Skipped is not green.** Put the runner's skipped/pending count in the evidence table; a
   suite that skipped tests because an env var or service was missing is NOT GREEN, name what
   was missing.
   **A red gate: regression or already red?** Look first at the base branch's last CI run for
   that gate (`gh run list --branch <base> --limit 1`). Only when there is none, rerun the
   command on the base in a throwaway worktree, and only if it runs there without installing
   dependencies; "already red" means the SAME error, never a missing module or env (that is
   "not measured"). Remove it with `git worktree remove --force <tmp>`. Already red on base is
   named in the PR and still blocks `merge_policy: auto` (Step 5 falls back to ask); it is
   never fixed by deleting, skipping or relaxing the gate.
3. **LOC**: run `flowkit loc-health` when flowkit is installed (it reads `loc_limit` and lists
   every file over it); otherwise `wc -l` the changed files.
   A file over `loc_limit` that IS part of the current work → do the split RIGHT THERE, same
   branch, same cycle, before creating the PR (the split is part of the work, not a separate
   PR). A legacy file over the limit that was barely touched or only detected in passing → do
   NOT block: create a task in docs/TASK_TODO.md (via pm-tasks) so it isn't lost, and continue.
4. **Secret scan on the diff**: run `gitleaks git --staged --redact` when gitleaks is installed
   (the same engine as the pre-commit hook), and read the unstaged diff too.
   Without it, match `git diff` staged+unstaged against PATs/tokens (`ghp_`, `sk-`, `AKIA`),
   private keys, DSNs/connection strings and passwords in env files.
   Any hit = HARD STOP, name the file:line, never commit. `.env*` files never enter a commit.
   HARD STOP ends the run: report, give the unstage command and wait; never unstage the secret
   and commit the rest (the key may already need rotating).

## Step 2: Quality pass

Invoke `/simplify` on the diff (the user's recurring "¿algo que optimizar/mejorar?"
formalized) only when the diff exceeds the `simplify` threshold (default 500 changed lines;
`off` = never automatically). Below the threshold, run it only on explicit request. Apply what
it finds or record why not. Future: per-area importance thresholds (e.g. anything touching
auth), noted as an evolution, not implemented.

**Lint health on the diff (JS/TS/React repos).** Run `flowkit lint-health` and read it against
the DIFF, not the whole tree: a NEW blanket `eslint-disable` (no rule named), or a rule newly
turned `off`/`0` in the eslint config, is a finding; that is a gate the diff just switched off
(a false green). A **scoped, reasoned** disable the diff adds
(`/* eslint-disable <rule> -- why */`) is fine and never a finding. Pre-existing holes in
untouched files are advisory only; do not block the PR on them (note them for a task if worth
it). When a diff turns a rule off, `flowkit lint-health --measure '<rule>'` quantifies what that
now hides. The check never auto-fixes and never blocks a commit; it informs the report.

**Lockfile changed → run `flowkit lint-health --canary`.** If the diff touches a lockfile
(`package-lock.json`, `pnpm-lock.yaml`, `yarn.lock`, …), a dependency bump may have silently
shifted lint/typecheck coverage with no code change; an upgrade can unscope a preset and stop a
whole extension from being linted. The canary plants a violation per extension and confirms the
gate still catches it (or surfaces a parse error). A green lint proves nothing if a dep bump
quietly stopped the linter from reaching those files.

**Tests in the diff (always).** Two checks, both from field failures, not theory. (1) Every
test the diff ADDS must fail when the thing it guards breaks: read the assertion, or flip the
fixture once and watch it go red. A check that only looks at an exit code, or greps a substring
that also matches the negative ("no leaks found" contains "leaks found"), passes forever and
proves nothing. (2) A `fix` commit with no test change is a finding unless the message says why
(no harness, not reproducible, covered by an existing test named there). The regression test is
what stops the same bug from shipping twice, and it tends to pay for itself within a PR.

**Comment hygiene (always, regardless of the simplify threshold).** Scan the diff for comment
blocks longer than ~3 lines that narrate the logic. Reduce each to a terse WHY reference; if
the explanation is worth keeping, move it to the repo's docs/ and leave a one-line pointer in
the code (route to `/doctos` when the content is large enough to need placement).

**Language: code in English (always).** English is the codebase's base language. Read the diff
for **file names, identifiers (functions, variables) and comments** the change introduces in
another language (`calcularFactura` → `computeInvoice`, a Spanish comment → English + terse).
This is a **judgment call, not a grep**: domain terms, proper nouns and established names in the
repo are fine; the target is NEW code drifting off English. Flag it in the report; never rewrite
someone's code silently.

## Step 3: Bookkeeping

- Docs whose claims the diff invalidates → fix if trivial, otherwise route to `/doctos`.
- Completed tasks → delegate to `/pm-tasks` (TASK_TODO.md → TASK_COMPLETED/YYMM.md).
- A change users will notice, in a repo with a CHANGELOG → `/changelog` writes its fragment in
  `changelog.d/` (never an edit to CHANGELOG.md or the version; the release does that).
- Repo uses Tasky MCP → sync the task there too (comment + status) so the two
  never diverge.

## Step 4: PR on the CURRENT branch

On the handoff path this is where the user types `/ship`: stop after the evidence table, with
the PR row reading "handed off to /ship". Steps 4-6 below are the self-driven path.

- **Check whether the ground moved first.** In repos where the owner also pushes directly while
  an agent works, the spec you implemented against can be rewritten under you. Before opening the
  PR, fetch and diff the base against where this session started, scoped to the files the work
  was based on: `git fetch -q origin && git diff --stat <session-start-sha>..origin/<base> -- <those files>`.
  Anything there is a finding: say what changed and let the user decide (rebase, adjust, or
  proceed) instead of opening a PR against a spec that no longer exists. Field case: a spec point
  was rewritten mid-implementation and only surfaced by accident in the merge output.
- **Never create a new branch without being asked** (recurring correction in the corpus). The
  branch you're on is the branch that ships. On a protected or PR-only default branch, Step 0
  already stopped and proposed one; without the user's OK there, there is no PR.
- Title/description per repo convention. With no PR template, the body is **What** (the
  change, for the reader), **Left out** (scope consciously not done), **Verified** (the
  evidence table) and **Not verified** (its NOT DONE rows and anything only reasoned about,
  never run). Respect release prefixes where configured
  (e.g. `STAGING RELEASE:` / `PROD RELEASE:` only on staging/prod branches, never develop).
- Assign the configured reviewer in team repos.
- **gh CLI failure mode**: if `gh` fails (auth expired, TLS/keychain), report the EXACT error,
  ask the user to re-auth (`gh auth login`), retry ONCE; never loop on a broken gh.

## Step 5: Merge governed by policy

- `auto`: gates green + required proofs green → merge now, then Step 6. Any gate or proof
  failed → behave as `ask`.
- Promotion branches (`stg`, `prod`, or any `release_prefix` target): merge commit or
  fast-forward, never squash; a squash leaves the branches with different histories and the
  next promotion conflicts on changes already shipped.
- `ask`: show the exact commands that WILL run (merge method, branch deletion) and WAIT for
  explicit OK. No merge, no PR close, no branch delete without it. Silence is not consent.

## Step 6: After the merge

`git checkout <default branch> && git pull` (repos with symlinked checkouts serve whatever
branch is checked out; returning to main is mandatory, not cosmetic). Branch cleanup per
config. Re-verify working tree is clean. When the config has `deploy_check` (a shell command
that prints the deployed version), run it and put what it prints in the evidence table;
"merged" is not "running". A deploy that is still building shows the old version: if the
platform says it is not done, the row reads "deploy_check: not verified, deploy in progress",
never a failure and never a sleep loop. When the platform says the deploy finished (or failed)
and `deploy_check` still shows the old version or errors, the release failed: put that in the
table and hand off to `/deploy-doctor` with the evidence table as its input, instead of trying
fixes from here. When older branches or worktrees pile up, run `flowkit janitor` and show its
table; deleting them stays the person's call, never a step of this skill.

## Step 7: Evidence report (kills the "¿seguro?")

Close with a table, every row is a claim WITH its proof:

| Gate | Command | Result |
|---|---|---|
| Identity | `git remote get-url origin` | repo ✓ branch ✓ |
| Lint | `<cmd>` | 0 errors / 0 warnings |
| Floor-guard | `flowkit floor-guard` | exit 0 (or exit 2: did not run) |
| Typecheck | `<cmd>` | exit 0 |
| Checks | each `checks:` command | N/N exit 0 |
| Build | `<cmd>` | exit 0 |
| Tests | `<cmd>` | N pass · N skipped (skipped > 0 names what was missing) |
| Proofs | `<smoke/e2e cmd>` | N/N pass |
| LOC | `flowkit loc-health` | no changed file over `loc_limit` |
| Secrets | diff scan | clean |
| PR | n/a | #N · URL · merged SHA `abc123` (or OPEN, awaiting OK; or handed off to `/ship`) |
| Tasks | n/a | moved: list (or none) |
| Docs | n/a | touched: list (or none) |
| Deploy | `deploy_check` | version shown (or not configured; or handed off to `/deploy-doctor`) |

Anything not done says NOT DONE with the reason. This table is the natural input for the
micro-standup journal entry.

## Boundaries

- Never pushes directly to a protected default branch; everything goes through a PR.
- Never merges under `ask` without explicit OK; never closes PRs on its own initiative.
- A failed gate produces a report, not a workaround. Secrets found = hard stop.
- Preship orchestrates; git hooks catch most pushes but not ones made with hooks off (the
  /ship watch). The layer that holds for every push is a required CI check (`flowkit ci`);
  recommend it once per repo where merges matter.
