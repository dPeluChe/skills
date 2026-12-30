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
  finished (offer standup). Not standup (it closes a session; preship closes one PR cycle).
allowed-tools: Read, Glob, Grep, Bash, Edit, Write, Skill, Agent
---

# Preship: gates and evidence before the PR

Turns the user's dictated ritual (lint → build → review → PR → merge → bookkeeping) into one
mechanical flow. Every "done" claim carries its command and output; the report kills the
"¿seguro? ¿ya todo?" round-trips.

| Load | When |
|---|---|
| `references/config.md` | The `## preship config` block is missing or incomplete, or a key's meaning is in doubt (schema, `merge_policy` scope, `required_proofs`, typecheck traps) |
| `references/quality-pass.md` | Step 2, every run that reaches it |

## Preship and the built-in /ship

Claude Code (CLI 2.1.330+) ships its own `/ship`: it commits the uncommitted files (in a public
repo it ships only committed work), pushes, opens the PR, reviews it with `/code-review`, then
**watches** it (fixes failing checks, answers review threads, merges the base in) until it is
merged or closed. It is a good PR driver and runs none of the repo's own local gates: lint 0
warnings, the real typecheck, required proofs, LOC, the evidence table. The watch's fix commits
skip the repo's git hooks.

*Checked: 2026-12-13 against Claude Code 2.1.346 (code.claude.com/docs/en/ship-command).*

The split: **preship decides whether the change is fit to ship; `/ship` drives the PR.**

- **Handoff (default when available)**: CLI session, repo on GitHub, user wants the review and
  the watch. Preship runs Steps 0-3, prints the evidence table, and tells the user to type
  `/ship` (a built-in command the user runs, not one preship invokes). Before handing off, the
  tree must hold only the intended files: `/ship` commits every uncommitted file, new ones
  included (public repo: committed work only, above).
- **Before the merge, re-gate**: if the watch pushed commits, they skipped the hooks. Run
  the repo's gate (Step 1) again on the final head, or confirm the CI gate is green, before the
  user merges. `flowkit hooks` stamps `.claude/skills/steward/SKILL.md` so the watch runs it before each push.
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

## Config per repo (fail loud on gaps)

Two places, read both. Schema and every key: `references/config.md`.

- **`.repokit.yml`** at the root: its `checks:` ARE the repo's lint, typecheck, build, test and
  proofs, already declared, so nothing to detect or confirm.
- **`## preship config`** in CLAUDE.md (legacy heading `## ship config` is read the same way): the
  commands of a repo without `.repokit.yml`, and what only preship uses (`merge_policy`,
  `reviewer`...). When both name a command, `.repokit.yml` wins and the report says so.
- `lint` / `build` / `test` / `typecheck` have **no safe default**: if neither place has them,
  detect from manifest scripts and CONFIRM with the user once; never guess silently.
- **A gate that passes without validating anything is a FALSE GREEN, worse than no gate.**
  When first wiring a repo's `typecheck:` (or any gate), confirm it FAILS on a real error in
  EACH area before trusting its green; a check you have never seen go red has not been
  verified.
- `merge_policy` defaults to **ask**, and team repos and supervised flows are `ask` even if
  the session feels fluid; Step 5 says what each value does.

## Step 1: Pre-gates (mechanical; any failure = stop with report)

**Repo with `.repokit.yml`:** run `repokit gate <base>` when repokit is installed. One command does
the secret scan (commits and uncommitted files), the lowered bar, file size and every check, and
goes on after a red one. Its lines are the evidence: `ok` is green, `BLOCKED` or `FAIL` stops,
`note` never blocks but goes in the report, `skip` did not apply and is never a green. From the
list below it leaves you warnings, skipped tests and "already red". Not installed: run each
command of `checks:` yourself (one with `when` only if a changed file matches) plus the list
below, and do not install it unasked.

**Without `.repokit.yml`:** `flowkit gate --full` runs the secret scan over the branch's commits
plus lint, typecheck, the `checks:` list, build, test and the matching `required_proofs` in one
command, every step even after a red one; use it when flowkit is installed and read its lines
into the evidence table (a `-` line is a step that did not apply, never a green). It does not run
`floor-guard`, `loc-health` or the scan of uncommitted changes: a green gate still needs those
three from the list below.

1. **Lint**: repo's lint command, 0 errors AND 0 warnings; no new `eslint-disable` (or
   equivalent) introduced by the diff. Run `flowkit floor-guard` when flowkit is installed:
   exit 1 means the diff lowers the bar (suppressions, `any`, skipped or deleted tests, lowered
   thresholds, softened CI); fix it or add a dated exception with a reason to
   `.floor-guard-allow` (for `lowered-bar` in `repokit gate`, to `allow:` in `.repokit.yml`). Exit 2 means it did not run: say so,
   never count it as green.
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
   every file over it); otherwise `wc -l` the changed files. Exit 2: no code file to measure, and the row says so.
   A file over `loc_limit` that IS part of the current work → do the split RIGHT THERE, same
   branch, same cycle, before creating the PR (the split is part of the work, not a separate
   PR). A legacy file over the limit that was barely touched or only detected in passing → do
   NOT block: create a task in docs/TASK_TODO.md (via pm-tasks) so it isn't lost, and continue.
4. **Secret scan on the diff**: run `gitleaks git --staged --redact --verbose` when gitleaks is
   installed (the same engine as the pre-commit hook; without `--verbose` it names no file), and
   read the unstaged diff too. Without `flowkit gate`, also scan the branch's own commits:
   `gitleaks git --redact --verbose --log-opts=<base>..HEAD`.
   Without it, match `git diff` staged+unstaged against PATs/tokens (`ghp_`, `sk-`, `AKIA`),
   private keys, DSNs/connection strings and passwords in env files.
   Any hit = HARD STOP, name the file:line, never commit. `.env*` files never enter a commit.
   HARD STOP ends the run: report, give the unstage command and wait; never unstage the secret
   and commit the rest (the key may already need rotating).

## Step 2: Quality pass

Load `references/quality-pass.md` and run each check on the diff: `/simplify` over the
`simplify` threshold, lint health on the diff and, when a lockfile changed, whether the lint
still reads every language (`repokit doctor --lint` or `flowkit lint-health --canary`), tests
the diff adds or a `fix` without one, a blind before/after comparison when the diff is a
refactor that is not trivial, comment hygiene, and code in English. Findings go in the report.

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

- `auto`: gates green + required proofs green → wait for the PR's CI (`gh pr checks <n> --watch`),
  then merge and go to Step 6. Any gate, proof or CI check failed → behave as `ask`. Right after
  the PR opens it can say "no checks reported": with PR workflows in `.github/workflows/`, wait
  and ask again; with none, say so in the evidence table.
- Promotion branches (`stg`, `prod`, or any `release_prefix` target): merge commit or
  fast-forward, never squash; a squash leaves the branches with different histories and the
  next promotion conflicts on changes already shipped.
- `ask`: show the exact commands that WILL run (merge method, branch deletion) and WAIT for
  explicit OK. No merge, no PR close, no branch delete without it. Silence is not consent.

## Step 6: After the merge

`git checkout <default branch> && git pull` (repos with symlinked checkouts serve whatever
branch is checked out; returning to main is mandatory, not cosmetic). In a linked worktree that
checkout fails: pull in the main checkout, then `git worktree remove` this one. Branch cleanup per
config. Re-verify working tree is clean. When the config has `deploy_check` (a shell command
that prints the deployed version), run it and put what it prints in the evidence table;
"merged" is not "running". A deploy that is still building shows the old version: if the
platform says it is not done, the row reads "deploy_check: not verified, deploy in progress",
never a failure and never a sleep loop. When the platform says the deploy finished (or failed)
and `deploy_check` still shows the old version or errors, the release failed: put that in the
table and hand off to `/deploy-doctor` with the evidence table as its input, instead of trying
fixes from here. When older branches or worktrees pile up and repokit is installed, run
`repokit janitor` and show its list; deleting them stays the person's call, never a step of this skill.

## Step 7: Evidence report (kills the "¿seguro?")

Close with this table, also when the report has more to say. Every row is a claim WITH its proof,
so the Command column never drops:

| Gate | Command | Result |
|---|---|---|
| Identity | `git remote get-url origin` | repo ✓ branch ✓ |
| Lint | `<cmd>` | 0 errors / 0 warnings |
| Floor-guard | `flowkit floor-guard`, or `lowered-bar` in `repokit gate` | exit 0 / ok (or exit 2: did not run) |
| Typecheck | `<cmd>` | exit 0 |
| Checks | each `checks:` command | N/N exit 0 |
| Build | `<cmd>` | exit 0 |
| Tests | `<cmd>` | N pass · N skipped (skipped > 0 names what was missing) |
| Proofs | `<smoke/e2e cmd>` | N/N pass |
| Refactor | blind before/after comparison (only when Step 2 asks for it) | no difference / differences listed / not verified (why) |
| LOC | `flowkit loc-health`, or `file-size` in `repokit gate` | no changed file over `loc_limit` |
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
  /ship watch). The layer that holds for every push is a required CI check (`repokit gate`
  in CI, or `flowkit ci`, which reads the gate's config from the PR base); recommend it once per
  repo where merges matter.
