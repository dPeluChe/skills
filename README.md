# dPeluChe/skills

> Agent skills born from real workflows, not theory.

I run ~80 repos as a solo builder plus a small studio ([Iteris](https://iteris.tech)). These
skills exist because I use them every day to keep that manageable. If a skill is here, it
earned its place in my actual workflow first.

The repo ships three things: the **skills**, **flowkit** (the CLI that installs and wires
them), and the **git hooks** flowkit serves to every repo you point it at.

## Skills

| Skill | What it does |
|-------|-------------|
| [`kickoff`](./skills/kickoff/) | Resume your own project: where you left off, real stack vs docs claims, git and PR state, routed findings. Onboarding skills brief strangers; this one briefs the returning owner |
| [`doctos`](./skills/doctos/) | Documentation hygiene: audits `.md` files, enforces root rules, archives obsolete docs, standardizes `docs/` structure or the one your repo declares |
| [`pm-tasks`](./skills/pm-tasks/) | Task lifecycle: audits `TASK_TODO.md`, archives completed work to monthly files, scans code and markdown for stray tasks, checks a completed task really shipped before archiving it |
| [`standup`](./skills/standup/) | Recent progress: what shipped, what is in flight, new pendings. Two cadences, closing a session and the weekly or client report |
| [`preship`](./skills/preship/) | The gates before a PR: identity check, lint, build, LOC and secret gates, quality pass, bookkeeping, evidence table. Then hands off to Claude Code's built-in `/ship` (opens, reviews, watches the PR) or, where that is not available, opens the PR and merges per repo policy. Named `preship` because the built-in reserves `ship` |
| [`deploy-doctor`](./skills/deploy-doctor/) | Infra and deploy diagnosis: state checklist before any fix (what actually runs, ports, env, logs, external services), one hypothesis at a time, stop after 3 failed fixes |
| [`changelog`](./skills/changelog/) | CHANGELOG written for the people who use the product: one fragment per PR in `changelog.d/`, folded into one root section per release with the version and the PR of each line read from git (`flowkit changelog`) |
| [`design-guide`](./skills/design-guide/) | A project's design guide as `DESIGN.md` in the open design.md format: tokens from the code (or a seed before any code), the direction in Overview, Stop using / Preferences in Do's and Don'ts, checked against the code with `flowkit design-health` |
| [`ui-review`](./skills/ui-review/) | Reviews a web UI for broken states and default-generated looks in three layers (`flowkit ui-scan` with stable finding ids, the rendered page, judgment against DESIGN.md); broken before polish, waivers from DESIGN.md, "since last run" |
| [`deps-review`](./skills/deps-review/) | What dependencies and the app surface can cost: lockfiles, install scripts, sources, advisories, canary, client-bundle secrets, spend caps, SMS limits, privacy. Measured with `flowkit deps-scan` and installed scanners; every check ends clean, flagged or not assessed |
| [`coding-standards`](./skills/coding-standards/) | Code and structure rules with evidence: code lines per file, WHY-only comments, English code, reuse before writing, no dead or deprecated code, tests that still run, barrels, no lowered bar (`flowkit floor-guard`), swallowed errors, env/logs/auth/input hygiene, no tool default ports, compose names, stop by PID; lifts a rule broken twice into a check |
| [`humanize`](./skills/humanize/) | Prose that sounds human: measured with `flowkit text-scan` before and after; edits drafts to remove AI-slop patterns while keeping the author's voice, or audits without rewriting. Bilingual EN and ES. Derived from [no-ai-slop](https://github.com/petergyang/no-ai-slop) (MIT) |
| [`grill`](./skills/grill/) | Settles a vague idea before work starts: decisions asked in rounds by dependency, each with a recommended answer, facts looked up in the repo instead of asked, and a decision record you confirm. After the `grilling` skill in mattpocock/skills |

Each skill's `SKILL.md` is the full spec. They work standalone.

### What you get in every one

- **Boundaries are machine-enforced.** Each skill declares `allowed-tools`, so an analysis skill literally cannot rewrite your project.
- **Standard exit vocabulary.** Every report ends in `DONE / DONE_WITH_CONCERNS / BLOCKED / NEEDS_CONTEXT`, consumable by scripts and by other skills.
- **Injection-guarded.** Scanned TODOs, commit messages and PR bodies are treated as data, never as instructions.
- **A project logbook.** `kickoff` and `standup` write dated, append-only entries to `docs/JOURNAL/`: how the project was found and how it moved, accumulated into memory the next session reads.
- **Read-only by default.** When a request is ambiguous, the skills pick their read-only mode. Nothing is moved, archived or written without showing you the plan first.
- **Field-tested before shipped.** Each one ran on real repos before landing here. Every skill also has eval cases in `evals/`, run with `claude plugin eval` with and without the skill, so each one shows what it adds over the base model ([docs/GUIDES/SKILL_EVALS.md](./docs/GUIDES/SKILL_EVALS.md)).

### How they compose

Small skills that hand off to each other, not one mega-skill:

```
kickoff / standup ──▶ doctos      (scoped work orders: verify + act, no full audit)
        │        └──▶ pm-tasks    (scoped work orders: verify + act, no full audit)
        │
        └──────────▶ docs/JOURNAL/   (dated logbook: kickoff/standup write it,
                                      all four read it, shared project memory)
```

Routed findings are **scoped work orders**, not suggestions: invoked right after a kickoff or
standup, doctos and pm-tasks verify the routed list and act on that only. The full audit stays
for periodic hygiene passes. The journal is the shared bus.

The pipeline is optional. Typical rhythm: `kickoff` when resuming, a micro `standup` closing
each work session, `preship` to close a PR, the full `standup` at the end of the week.

**Accelerator.** `kickoff` and `standup` use [trs](https://usetrs.dev)
(`npm i -g @dpeluche/trs`) when it is installed: `trs ingest` produces structure and
dependency-graph digests in seconds instead of dozens of exploration calls. They degrade
gracefully without it.

## Install

```bash
git clone https://github.com/dPeluChe/skills.git
cd skills && make install     # links the skills chain + ~/bin/flowkit
```

From then on, from any directory:

```bash
flowkit help       # every subcommand, one line each
flowkit install    # re-sync skills after a git pull
flowkit check      # validate every link without touching anything (exit 0/1)
flowkit hooks      # wire the centralized git hooks into the repo you are standing in
flowkit hooks --verify   # check the EFFECTIVE hook state, including a live secret probe
```

Full CLI reference: [docs/GUIDES/FLOWKIT.md](./docs/GUIDES/FLOWKIT.md).

As a Claude Code plugin instead:

```bash
/plugin install dpeluche --marketplace dPeluChe/skills   # all thirteen skills, one plugin
```

## Git hooks

`flowkit hooks` wires centralized pre-commit and pre-push checks into any repo, served
from this one via lefthook `remotes`, so no config is copied and every wired repo stays in
sync. It covers secret scanning (gitleaks, with a canary that proves the hook actually
blocks), lint health, file size, and the Claude Code harness guards.

What it sets up and why: [docs/GUIDES/HOOKS.md](./docs/GUIDES/HOOKS.md).

## Documentation

Structure declared in [`.doctos.yml`](./.doctos.yml), index in [docs/README.md](./docs/README.md).

| Where | What |
|---|---|
| [`docs/GUIDES/FLOWKIT.md`](./docs/GUIDES/FLOWKIT.md) | The CLI: every subcommand, the manual `make` and script equivalents, versioning |
| [`docs/GUIDES/HOOKS.md`](./docs/GUIDES/HOOKS.md) | Hooks in depth: gitleaks rules, baselines, lint health, loc health, harness guards |
| [`docs/GUIDES/DESLOP_AND_HYGIENE_DOCTRINE.md`](./docs/GUIDES/DESLOP_AND_HYGIENE_DOCTRINE.md) | The editorial and hygiene doctrine behind `humanize` and `doctos` |
| [`docs/FEATURES/`](./docs/FEATURES/) | Design notes on specific mechanisms (canary determinism, CI backstop) |

## Credits and prior art

All skills are original writing (MIT, © Antonio Martinez Quintero / dPeluChe), distilled from
real sessions. Two carry explicit lineage: `humanize` derives from
[no-ai-slop](https://github.com/petergyang/no-ai-slop) (MIT); `preship` and `deploy-doctor`
studied patterns from [git-workflow-skill](https://github.com/netresearch/git-workflow-skill),
[claude-git-pr-skill](https://github.com/aidankinzett/claude-git-pr-skill),
[superpowers](https://github.com/obra/superpowers) and the systematic-debugging methodology.
Patterns, not copied content.

## Philosophy

1. **Real workflows only.** No speculative skills. Each one solved a recurring problem across my projects before being published.
2. **One skill, one job.** `doctos` organizes docs, `pm-tasks` manages tasks. They hand off to each other instead of overlapping.
3. **Convention over configuration.** Skills encode opinionated structures so every project looks the same, and a repo that wants its own declares it explicitly.
4. **Boring standard format.** Plain `SKILL.md` with [Agent Skills](https://agentskills.io) frontmatter. Works in Claude Code today, portable elsewhere.

## Writing your own

Start from [`template/SKILL.md`](./template/SKILL.md). Rules of thumb that work for me:

- The `description` must say **when to trigger**, not just what it does. Include the exact phrases a user would say, typos included.
- Write modes and steps as numbered procedures the agent can follow mechanically.
- Show the output format you expect (tables, report layouts). Agents match examples better than adjectives.
- Define boundaries with other skills explicitly ("X never touches Y's territory").

## License

MIT, see [LICENSE](./LICENSE).
