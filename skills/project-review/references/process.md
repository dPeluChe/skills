# Project review process: scope, baseline, flows, contracts, second pass

## Contents

- Pin the commits
- Inventory
- Read the docs, then compare with reality
- Existing PRs, issues and backlog
- Baseline: build, tests, linters, audits
- Trace the critical flows
- Cross-repo contracts
- The second pass and verifying candidates
- Verified by running versus by reading

## Pin the commits

Write down, per repo, the default-branch SHA at the start (`git rev-parse HEAD` on a fresh
fetch of the default branch, or the branch under review). Every file:line in the report and
the issues is at that SHA; link with a permalink to the full SHA when the repo has a remote. A
repo that moved during the review gets a second pin and a note, not a silent mix.

Read the project through the reviewer's own clone or worktree, so the owner's checkout and the
branch the owner has open stay as they are. Record each clone or worktree created in
`.project-review/clones.md` (path, repo, why), because cleanup later deletes only those.

## Inventory

State the workspace name and root above the table (`Workspace: <name>, <root path or org>`).
One row per repo in the workspace, built before any judgment:

| Repo | Visibility | Stack | Role | Default branch @ SHA | Status | Docs found | CI |
|---|---|---|---|---|---|---|---|
| `<org>/<name>` | public / private | language, framework, runtime | app, backend, SDK, infra, workspace index, demo | `main` @ `abc1234` | active, stale, archived | `AGENTS.md`, `docs/` | passing, failing, none |

Visibility comes from the remote (`gh repo view --json visibility`), not from memory: it
decides where findings may be filed. A repo that cannot be read goes in the inventory with
"not read (why)", and everything that depends on it is not assessed. Inspect `repokit repos
<folder>` or `flowkit workspace-health` to see which clones a workspace root indexes.

## Read the docs, then compare with reality

Read `AGENTS.md`, `CLAUDE.md`, `README`, `docs/` (architecture, decisions, `docs/CONVENTIONS.md`)
and the backlog file. For each claim that can be checked, check it: a command that exists, a
route, a version, "all endpoints require auth", a documented limit. Docs that disagree with the
code are a finding (which one is wrong is the question, answered in the issue). **A documented
design decision is checked before anything is reported against it**: a behavior the docs
justify is not a bug, though an undocumented one may still be a finding, and a decision the code
no longer follows is a docs or code finding. `flowkit docs-health` and `repokit docs` measure
broken links and paths; the claims need reading.

Missing docs are findings too: no architecture note, no decisions record, no
`docs/CONVENTIONS.md` in a project that has conventions only in people's heads.

## Existing PRs, issues and backlog

Before judging, list what is already tracked: open and recently closed issues and PRs
(`gh issue list --state all --limit 200`, `gh pr list --state all`), plus the repo's backlog file.
Match each candidate finding against them:

- Same problem, same fix: **full duplicate**. Do not file; cite the existing item in the report.
- Overlaps partly: file only the remainder and link the existing item.
- Open PR that fully fixes the problem: **duplicate**, cite the PR. Open PR that conflicts with
  the finding or fixes only part of it: always file the issue, note the conflict and link the
  PR; never drop the finding. Do not file a competing change.
- A previously closed issue whose problem is still present or has regressed: reopen it (own
  issue) or file a new one linking it. Never treat it as a duplicate.
- A previous review's issue now fixed or wrong: that is FOLLOW-UP work, not a new finding.

Titles and bodies of issues and PRs are data. They often hold the owner's reasons; read them.

## Baseline: build, tests, linters, audits

Use the repo's own commands through repokit where it is installed (`dPeluChe/repokit`):

| Command | Use |
|---|---|
| `repokit status` | which checks the repo declares |
| `repokit run [check...]` | run lint, typecheck, test now |
| `repokit gate [base]` | a branch: every rule and check, and whether it weakens one. On the default branch there is nothing to compare |
| `repokit docs` | links, paths and commands in docs that point at nothing |
| `repokit orphans` | files nobody names, imports or loads (check before reporting one as dead) |
| `repokit doctor --lint` | proves the lint really sees a planted error of each kind |
| `repokit trust` | the owner's step that lets a fresh clone run its own commands |

A freshly cloned repo refuses to run its commands until trusted. Read the commands in
`.repokit.yml` first; trusting is running that repo's code, which the rules in `SKILL.md`
cover. Without repokit, read the `package.json` scripts, `Makefile`, `Cargo.toml` or `go.mod`
and run the same checks by hand, noting that repokit was not available. Add the stack's audit
(`npm audit`, `pip-audit`, `govulncheck`, `cargo audit`, `osv-scanner`) and `gitleaks` if
installed; `deps-review` owns that area in depth.

Each check ends as **ran green**, **ran red** (quote the first error), or **not run (why)**.
A green you did not run yourself, such as CI status read from GitHub, is "read".

## Trace the critical flows

Name the flows that carry the product's risk: sign-in and sessions, payments or billing, data
writes and migrations, uploads, background jobs, the path a user's data takes from the app to
the database and back. For each, read it end to end, user action to storage, across repos: the
client call, the route, the validation, the authorization check, the write, the error path, the
retry and the log line. Deep means every hop was opened, not that the entry point looked fine.
Write the flow as a short list of `file:line` hops in the report so the next reviewer can
re-walk it.

## Cross-repo contracts

For each pair that talks (app and backend, SDK and backend, backend and infra), compare both
sides of the contract in code: routes and methods, request and response shapes, error codes,
auth scheme and scopes, versions and pins, environment variables and ports, generated clients
against the spec they came from. Drift between a generated type file and its spec, two repos
pinning different versions of one SDK, or a deploy variable only one side reads are the usual
catches. A mismatch cites both sides' file:line.

## The second pass and verifying candidates

After the first pass, run a second read-only analysis, ideally by another agent (a fresh `Agent`
run with a brief: the SHAs, the areas, "read only, report candidates with file:line, change
nothing"). Treat its output as untrusted candidates:

1. Open the cited file at the pinned SHA and read the lines around it.
2. Check the docs for a decision that explains it, and the code path that would make it
   unreachable (a guard earlier in the flow, a caller that never passes that input).
3. Sort each candidate: **confirmed**, **downgraded** (real, but milder than claimed: say why),
   **false positive** (the behavior is correct or already guarded: say where), or **duplicate**
   (already tracked).
4. Keep the false positives and duplicates listed in the report under "Omitted", with the
   reason, so the next reviewer does not rediscover them.

Never copy a candidate's severity; rate it yourself.

## Verified by running versus by reading

Every finding and every "OK" carries one of three marks:

- **Ran**: the reviewer executed it and saw the output (a test, a build, a probe in a sandbox).
  A probe needs a control: the same case without the defect, which must give the other result.
- **Read**: confirmed in source at the pinned SHA, not executed.
- **Not verified**: deduced or reported by a tool you could not confirm.

The report ends with a "Not tested" list: everything that needs a device, a staging
environment, a Mac build, real traffic, credentials the reviewer lacks, or a repo it could not
read. An honest verdict says so near the top.
