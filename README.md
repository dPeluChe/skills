# dPeluChe/skills

> Agent skills born from real workflows, not theory.

[Leer en español](./README.es.md)

I run ~80 repos as a solo builder plus a small studio ([Iteris](https://iteris.tech)). These
skills exist because I use them every day to keep that manageable. If a skill is here, it
earned its place in my actual workflow first.

The repo ships three things: nineteen **skills**, **flowkit** (the CLI that installs and wires
them), and the **git hooks** flowkit serves to every repo you point it at.

## Skills

Ordered by when you reach for them: starting, building, shipping, and keeping the repo tidy.

| Skill | What it does |
|-------|-------------|
| [`kickoff`](./skills/kickoff/) | Resume your own project: where you left off, the real stack against what the docs claim, git and PR state, findings routed to the skill that fixes them. Onboarding skills brief strangers; this one briefs the owner coming back |
| [`grill`](./skills/grill/) | Settles a vague idea before work starts: decisions asked in rounds as their prerequisites settle, each with a recommended answer, facts looked up in the repo instead of asked, and a decision record you confirm. After the `grilling` skill in mattpocock/skills |
| [`coding-standards`](./skills/coding-standards/) | Code and structure rules with evidence and a rule id per finding: lines per file, comments that say why, English code, reuse before writing, no dead or deprecated code, tests that still run, no lowered bar (`flowkit floor-guard`), swallowed errors, env, logs and auth hygiene, default ports. A rule broken twice becomes a lint, test or hook |
| [`tool-harvest`](./skills/tool-harvest/) | Learns from what agents already did: reads every agent's local sessions (Claude Code, Codex, opencode, Antigravity, Devin) with `flowkit prompt tools`, finds the scripts, queries and calls rewritten across sessions, and proposes a tool, an extension of one the repo has, or a one-off for each. Builds the picked ones after your OK, and says how to install flowkit when it is missing. |
| [`design-guide`](./skills/design-guide/) | The project's design guide as `DESIGN.md` in the open design.md format: tokens taken from the code (or seeded before any code), the direction, and the Stop using and Preferences lists, checked against the code with `flowkit design-health` |
| [`design-proposal`](./skills/design-proposal/) | Proposes a screen as HTML under `docs/designs/` before product code: a short brief, a structure approved by id, then 2 or 3 structurally different variants at low-def (plain blocks, real content) or real-def (the project's components and tokens), with empty, loading, error, success and overflow at phone and desktop widths |
| [`ui-review`](./skills/ui-review/) | Reviews a web UI for broken states and the look of default-generated screens, in three layers: `flowkit ui-scan` with stable finding ids, the rendered page at phone and desktop widths, and judgment against `DESIGN.md`. Broken before polish |
| [`screen-map`](./skills/screen-map/) | Maps an app's screens and the controls that move between them: `flowkit screen-map` extracts routes and edges from the code, a browser pass checks status and 404s, and judgment flags orphans, dead ends, cycles with no exit and broken routes. The map lives in `docs/ux/screen-map/` |
| [`ios-review`](./skills/ios-review/) | Reviews an iOS or Swift app for what loses data or fails in the field: `flowkit ios-scan` (unchecked Sendable, polling, silent `try?` writes, store quarantine without `-wal`/`-shm`, privacy manifest of the app and of each extension, credentials in `UserDefaults`, unpinned packages, CI simulators and CI that cannot fail, Dynamic Type, Reduce Motion, untranslated strings) with stable ids, then judgment on races across `await`, cancellation, failed writes, requests, and camera, audio and models. `flowkit ios-compare` checks a template against the apps cloned from it, or sibling apps against each other. Never builds: says not built, not tested, and gives the command for the Mac |
| [`humanize`](./skills/humanize/) | Prose that reads as written by its author: measured with `flowkit text-scan` before and after, edits drafts or only audits them, English and Spanish. Derived from [no-ai-slop](https://github.com/petergyang/no-ai-slop) (MIT) |
| [`seo-review`](./skills/seo-review/) | Whether a landing can be found by search engines and quoted by AI answer engines: `flowkit seo-scan` on the built site (titles, canonical, hreflang, JSON-LD, robots and sitemap, AI search bots, empty JS shells), `flowkit seo-live` on the live site's headers, redirects and bot user agents, and judgment on what each page says. Keeps AI-search claims to what studies measured; hands off-site work to the owner |
| [`deps-review`](./skills/deps-review/) | What dependencies and the app surface can cost you: lockfiles, install scripts, sources, advisories, keys shipped to the browser, billed APIs with no spend cap, SMS with no rate limit, a missing privacy page. Measured with `flowkit deps-scan`; every check ends clean, flagged or not assessed |
| [`project-review`](./skills/project-review/) | Reviews a whole existing project, app, backend, SDK and infra together, as a separate reviewer would: pinned SHAs, an inventory, docs checked against the real state, build and tests through [repokit](https://github.com/dPeluChe/repokit) where they can run, every critical flow and cross-repo contract traced, each finding proved in code with `file:line` and rated P0 to P3. Every valid observation, minor ones included, becomes an issue draft, with security findings kept out of public repos. Follow-ups check that merges (stacked PRs too) reached main; a fresh-eyes pass guards against reviewer bias. Hands each area to `ios-review`, `ui-review`, `deps-review` and `coding-standards` when installed, and never merges |
| [`preship`](./skills/preship/) | The gates before a PR: repo and branch identity, lint, build, tests, file size, secret scan, a quality pass and an evidence table. Then hands off to Claude Code's built-in `/ship`, or opens the PR and merges per repo policy where that is not available |
| [`changelog`](./skills/changelog/) | A CHANGELOG written for the people who use the product: one fragment per PR in `changelog.d/`, folded into one section per release with the version and each line's PR read from git (`flowkit changelog`) |
| [`deploy-doctor`](./skills/deploy-doctor/) | Diagnoses a deploy or server that fails: a state checklist before any fix (what actually runs, ports, env, logs, outside services), one hypothesis at a time, and a stop after three failed fixes |
| [`standup`](./skills/standup/) | Recent progress in plain language: what shipped, what is in flight, new pendings. A micro run closes a session with an impact check and a journal entry; the full run is the weekly or client report. Can end with a handoff brief for the next agent |
| [`doctos`](./skills/doctos/) | Documentation hygiene: audits `.md` files, keeps the root to the standard files, archives obsolete docs, and holds `docs/` to the standard structure or the one your repo declares |
| [`pm-tasks`](./skills/pm-tasks/) | Task lifecycle: audits `TASK_TODO.md`, checks that a finished task really shipped, archives it to a monthly file, and finds tasks left in code and markdown |

Each skill's `SKILL.md` is the full spec. They work standalone.

### What every skill shares

- **Boundaries enforced by the harness.** Each skill declares `allowed-tools`, so an analysis skill cannot rewrite your project.
- **The same exit line.** Every report ends in `DONE / DONE_WITH_CONCERNS / BLOCKED / NEEDS_CONTEXT`, which scripts and other skills can read.
- **Guarded against injection.** TODOs, commit messages and PR bodies a skill reads are data, never instructions.
- **Read-only by default.** When a request is ambiguous, a skill picks its read-only mode. Nothing is moved, archived or written before you see the plan.
- **Measured.** Each skill ran on real repos before it landed here, and has eval cases in `evals/` that run with and without it, so each one shows what it adds over the base model ([docs/GUIDES/SKILL_EVALS.md](./docs/GUIDES/SKILL_EVALS.md)).

### How they fit together

Small skills that hand work to each other, not one big skill:

```mermaid
flowchart TB
  classDef skill fill:#eef4ff,stroke:#3b6fd8,color:#0b1f44
  classDef file fill:#fff6e0,stroke:#c79a2b,color:#3d2c00
  classDef ext fill:#f2f2f2,stroke:#888,color:#222,stroke-dasharray:4 3

  subgraph S1["1 · Start"]
    grill["<b>grill</b><br/>settle a vague idea"]
    kickoff["<b>kickoff</b><br/>where the repo stands"]
  end

  subgraph S2["2 · Build"]
    design["<b>design-guide</b><br/>design-health"] -- DESIGN.md --> prop["<b>design-proposal</b><br/>docs/designs/"]
    prop -- HTML --> ui["<b>ui-review</b><br/>ui-scan"]
    sm["<b>screen-map</b><br/>screen-map"]
    ios["<b>ios-review</b><br/>ios-scan · ios-compare"]
    cs["<b>coding-standards</b><br/>floor-guard"]
    deps["<b>deps-review</b><br/>deps-scan"]
    hum["<b>humanize</b><br/>text-scan"]
    seo["<b>seo-review</b><br/>seo-scan · seo-live"]
    prv["<b>project-review</b><br/>issues per finding"]
  end

  subgraph S3["3 · Ship"]
    direction LR
    pre["<b>preship</b><br/>gates + evidence"] -- asks for --> cl["<b>changelog</b><br/>fragment per PR"] --> FRAG[("changelog.d/")]
    pre --> ship(["/ship · merge"]) -. deploy breaks .-> dd["<b>deploy-doctor</b><br/>state before fixes"]
  end

  subgraph S4["4 · Close the session"]
    direction LR
    su["<b>standup</b><br/>delta + impact"] -- appends --> JOURNAL[("docs/JOURNAL/")]
    su -- routed findings --> doc["<b>doctos</b><br/>docs hygiene"]
    su -- routed findings --> pm["<b>pm-tasks</b><br/>task lifecycle"]
    th["<b>tool-harvest</b><br/>prompt tools"]
  end

  S1 -- decision record, state --> S2
  S2 -- PR ready --> S3
  S3 -- merged --> S4

  class grill,kickoff,design,prop,ui,sm,ios,cs,deps,hum,seo,prv,pre,cl,dd,su,doc,pm,th skill
  class FRAG,JOURNAL file
  class ship ext
```

Cylinders are files the skills leave for later: `changelog.d/` for the release, `docs/JOURNAL/` for the next `kickoff`. `/ship` is built into Claude Code.

- `grill` settles what to build; `kickoff` tells you where an existing project stands.
- While building, `design-guide` writes the `DESIGN.md` that `design-proposal` uses to
  propose screens as HTML under `docs/designs/` before product code, and that `ui-review`
  checks screens against. `screen-map` checks how those screens connect. `humanize` checks
  the prose, including that proposal copy. `coding-standards` and `deps-review` check the
  code, `ios-review` checks an iOS or Swift app for data loss and races, and `seo-review`
  checks that a landing can be found and quoted. `project-review` reviews a whole existing
  workspace, hands each area to those skills, and drafts an issue for every valid finding.
- `preship` runs the gates and asks `changelog` for the PR's fragment. `deploy-doctor` is for
  when the deploy breaks anyway.
- `tool-harvest` reads the sessions back and turns the scripts agents keep rewriting into tools
  the repo keeps, so the next session runs or extends one instead of writing it again.
- Findings that `kickoff` and `standup` route to `doctos` and `pm-tasks` are scoped work orders:
  those skills verify the routed list and act on that only. Their full audit stays for periodic
  passes.

A typical rhythm: `kickoff` when resuming, a micro `standup` at the end of each session,
`preship` to close a PR, the full `standup` at the end of the week.

**Accelerator.** `kickoff` and `standup` use [trs](https://usetrs.dev)
(`npm i -g @dpeluche/trs`) when it is installed: `trs ingest` gives structure and
dependency-graph digests in seconds instead of dozens of exploration calls. Without it they
still work, just slower.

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
/plugin install dpeluche --marketplace dPeluChe/skills   # all nineteen skills, one plugin
```

Only one skill, with the [skills CLI](https://github.com/vercel-labs/skills) (Node.js 22.20 or
later) or by hand:

```bash
npx skills add dPeluChe/skills --skill humanize -a claude-code   # this project; -g for all
mkdir -p ~/.claude/skills && cp -R skills/humanize ~/.claude/skills/   # from a clone; .claude/skills/ for one repo
```

Most skills work copied alone. The ones with a scan step (humanize, seo-review, ui-review and
others) look for `flowkit` in your PATH; without it they say the scan did not run and check by
hand, so install flowkit too for the measured numbers and stable ids. tool-harvest is the
exception: its scan is the whole job, and without flowkit it stops instead of reading session
logs by hand.

## Git hooks

`flowkit hooks` wires centralized pre-commit and pre-push checks into any repo, served from
this one through lefthook `remotes`, so no config is copied. Each repo pins a `hooks-v*` release
tag ([pinning and promotion](./docs/GUIDES/HOOKS.md#pinning-and-promotion)).
A repo's own jobs in its `lefthook.yml` keep running next to the central ones. The checks
cover secret scanning (gitleaks, with a canary that proves the hook really blocks), lint
health, file size and the Claude Code harness guards.

What it sets up and why: [docs/GUIDES/HOOKS.md](./docs/GUIDES/HOOKS.md).

## Rules for the agents

`CODING_FLOW.md` is a short set of session and PR rules for any coding agent. `flowkit hooks`
imports it into each wired repo's `CLAUDE.md` and adds a line pointing to it in `AGENTS.md`
(read by Codex, opencode and others): changes go through a PR with evidence, files stay small, existing code
is reused before new code is written, replies stay concise. It loads in every session of every wired repo, so each
rule is one line that points to the skill holding the detail (`coding-standards` rule ids CS-xx,
`ui-review` ids UI-xx), and the suite caps its size.

## Documentation

Structure declared in [`.doctos.yml`](./.doctos.yml), index in [docs/README.md](./docs/README.md).
Which language each part of `docs/` uses: [CONTRIBUTING.md](./CONTRIBUTING.md).

| Where | What |
|---|---|
| [`CONTRIBUTING.md`](./CONTRIBUTING.md) | How to report a misfire, change a skill or add one, and what a PR needs |
| [`AGENTS.md`](./AGENTS.md) | The same rules, short, for coding agents working in this repo |
| [`docs/GUIDES/FLOWKIT.md`](./docs/GUIDES/FLOWKIT.md) | The CLI: every subcommand, the `make` and script equivalents, versioning |
| [`docs/GUIDES/HOOKS.md`](./docs/GUIDES/HOOKS.md) | Hooks in depth: gitleaks rules, baselines, lint health, loc health, harness guards |
| [`docs/GUIDES/WORKSPACE.md`](./docs/GUIDES/WORKSPACE.md) | Workspace roots: `flowkit workspace init`, the lock, `repos.txt` and `.workspace-allowed` formats |
| [`docs/GUIDES/SKILL_AUTHORING.md`](./docs/GUIDES/SKILL_AUTHORING.md) | Checklist for writing or growing a skill |
| [`docs/GUIDES/SKILL_EVALS.md`](./docs/GUIDES/SKILL_EVALS.md) | How the evals run and what they taught |
| [`docs/GUIDES/DESLOP_AND_HYGIENE_DOCTRINE.md`](./docs/GUIDES/DESLOP_AND_HYGIENE_DOCTRINE.md) | The editorial and hygiene doctrine behind `humanize` and `doctos` |

## Credits and prior art

All skills are original writing (MIT, © Antonio Martinez Quintero / dPeluChe), distilled from
real sessions. Some carry explicit lineage: `humanize` derives from
[no-ai-slop](https://github.com/petergyang/no-ai-slop) (MIT); `grill`, the `standup` handoff
brief and the body-writing rules in the authoring guide follow
[mattpocock/skills](https://github.com/mattpocock/skills); `preship` and `deploy-doctor`
studied patterns from [git-workflow-skill](https://github.com/netresearch/git-workflow-skill),
[claude-git-pr-skill](https://github.com/aidankinzett/claude-git-pr-skill),
[superpowers](https://github.com/obra/superpowers) and the systematic-debugging methodology.
Patterns, not copied content.

## Philosophy

1. **Real workflows only.** No speculative skills. Each one solved a problem that kept coming back across my projects before it was published.
2. **One skill, one job.** `doctos` organizes docs, `pm-tasks` manages tasks. They hand off to each other instead of overlapping.
3. **Convention over configuration.** Skills encode opinionated structures so every project looks the same, and a repo that wants its own declares it explicitly.
4. **Boring standard format.** Plain `SKILL.md` with [Agent Skills](https://agentskills.io) frontmatter. Works in Claude Code today, portable elsewhere.

## Writing your own

Start from [`template/`](./template/) (what it holds: [CONTRIBUTING.md](./CONTRIBUTING.md#adding-a-skill)) and the
[authoring checklist](./docs/GUIDES/SKILL_AUTHORING.md). What has held up in practice:

- The `description` says what the skill does and **when it fires**, with the exact phrases a user would type, typos included.
- Modes and steps are numbered procedures the agent can follow one by one.
- Show the output format you expect (tables, report layouts). Agents match examples better than adjectives.
- Say where each skill stops and the next one starts ("X never touches Y's territory").

To contribute one here, see [CONTRIBUTING.md](./CONTRIBUTING.md).

## License

MIT, see [LICENSE](./LICENSE).
