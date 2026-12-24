---
name: kickoff
description: >
  Analyze a project's real state before working on it: structure, actual stack, git/PR
  state, hot modules, docs-vs-reality mismatches and backlog health, in a report whose findings
  are routed to doctos (docs) and pm-tasks (tasks). Trigger when starting or resuming a project,
  slash or not, typos included: "revisa el proyecto para tener contexto", "retomemos este
  proyecto", "kickoff", "dame un resumen del proyecto", "qué hay aquí", "catch me up on this
  codebase", "no he tocado este repo en semanas". "en qué nos quedamos", "que quedo pendiente",
  "que sigue aqui", "ponme al dia" mean RESUME mode (light delta), not the full analysis. Not
  standup (recent delta only); doctos and pm-tasks ACT on findings, kickoff only analyzes.
allowed-tools: Read, Glob, Grep, Bash, Edit, Write
---

# Kickoff: Project State Analysis

Builds an accurate picture of a project before any work starts: what it IS (not what its docs claim), where it stands, and what needs attention. Read-only: it reports and routes; it never fixes. Its output is the natural input for `/doctos` (documentation findings) and `/pm-tasks` (task findings).

## Resume mode (the real daily trigger)

"¿En qué nos quedamos? ¿Qué quedó pendiente?" asks for **delta + pendings
in 30 seconds**, not the full analysis. In this mode jump straight to:

1. Latest `docs/JOURNAL/` entry (most recent STANDUP/KICKOFF), the starting point.
2. `git fetch` (no remote: skip it and drop `origin/<default>` below), then `git log --oneline HEAD origin/<default>` since that
   date (no journal: the last 15 commits) + `gh pr list --state open`.
3. Top of `docs/TASK_TODO.md` (most recent block).
4. Uncommitted work (`git status`): it usually IS the answer to "where was I?".

Report in this exact shape, labels in the user's language, nothing else
(a prose "≤10 lines" was ignored in every eval run; the template holds):

```
**Since <last session date>:** <what closed, max 3 one-line items>
**Open:** <uncommitted or in-progress work first, then top pendings, max 3>
**Next:** <one concrete action>
```

Side findings (stale backlog, drifted docs) get one closing line routed to
`/pm-tasks` or `/doctos`. Offer the full kickoff only if the delta reveals the
ground shifted a lot. The full analysis (Steps 1-5) is for cold resumes ("no he tocado esto en semanas") or when explicitly
requested.

## Why this exists

Resuming a project after weeks means rebuilding context from scratch, and trusting docs that may have drifted from reality. A kickoff that compares *claims* against *code* prevents the worst failure mode: confidently working from a stale mental model.

## Step 1: Data layer, prefer trs ingest

Check if [trs](https://usetrs.dev) is installed (`trs --version`). If it is, use it: it produces in seconds what would otherwise take dozens of tool calls:

```bash
trs ingest --agent --fresh -b 32k   # agent-optimized digest: structure, module roles, key files (cached by HEAD)
trs ingest --deps                   # import graph: which modules are load-bearing
```

The `--agent` format (trs ≥0.7) opens with the project's own description and infers module roles (entry/hub/leaf) from the import graph. Most of the "Core modules" section comes straight from it. `--fresh` reuses the cached digest when HEAD is unchanged, so repeated kickoffs cost milliseconds. The `--deps` graph reveals the real architecture: the most-imported files ARE the core, regardless of what the README says.

**If trs is not installed**: proceed manually: list the tree (ignoring node_modules/dist/target), read the package manifest, README, and entry points. Do not suggest installing it; name it only if the user asks how to make this faster. Never block on the tool being absent.

## Step 2: Git and delivery state

```bash
git status                     # uncommitted work?
git log --oneline -15          # recent activity + last-touched date
git branch -a                  # stale branches? (`repokit janitor`, if installed, sorts them; read-only)
gh pr list --state open        # open PRs (if gh available)
```

Root of a workspace (sub-repos cloned inside it, each with its own `.git`): run `flowkit
workspace-health` once and route its findings and notes into the report, then analyze the
sub-repo the user means instead of the index.

Note: date of last commit (is this project active, dormant, or abandoned mid-change?), unmerged branches with names that suggest unfinished features, and any uncommitted changes (someone stopped mid-work; surface this prominently, it's usually the "where was I?" answer).

**Team repos**: if the git history shows authors besides the user (e.g. authors other than you), add a dedicated step: new PRs and commits BY OTHERS since the last session (`git log --oneline --since=<last session> --author=<each>` / `gh pr list`), summarized as "what the team moved". Today the user asks for this by hand at the start of nearly every team-repo session; it belongs in the kickoff by default.

## Step 3: Reality check, claims vs code

This is the heart of the skill. Compare what the docs SAY against what the code SHOWS:

| Claim source | Verify against |
|--------------|----------------|
| README stack section | package manifest dependencies (package.json, Cargo.toml, etc.) |
| CLAUDE.md / AGENTS.md instructions | actual deps, actual scripts, actual structure |
| Docs feature lists / counts | actual routes, folders, modules |
| Setup instructions | actual scripts and env vars referenced in code |

Every mismatch is a finding for `/doctos`: a doc that names the wrong auth library or lists features that were deleted actively sabotages both humans and agents.

**Offer the CLAUDE.md fix.** When the mismatches live in CLAUDE.md / AGENTS.md, don't stop at reporting: offer to correct those specific facts right there (with the user's confirmation), since every future agent session inherits the lie. This is one of kickoff's two writes (see Boundaries): only agent instruction files, only verified facts, only with explicit OK. Everything else stays routed to `/doctos`.

**Flag uncertainty explicitly.** When something can't be determined (no manifest, ambiguous entry point, unreachable remote), say "could not determine X" in the report instead of guessing. A wrong confident claim in a kickoff poisons the whole session that follows it.

## Step 4: Health quick-scan

Light checks (full audits belong to the specialized skills):

- **Docs**: does `docs/README.md` exist? Loose .md files at root? Obvious naming chaos? → findings for `/doctos`
- **Broken links and unused files**: with repokit installed, `repokit docs` (exit 1 = links that point at nothing) and `repokit orphans` (files nobody names) take seconds: report the count and the worst one, routed to `/doctos` (docs) or `/pm-tasks` (a file to decide on). An orphan is a candidate, never "delete this". Not installed: skip it, no mention
- **Tasks**: does `docs/TASK_TODO.md` exist? When was it last touched vs last commit (a backlog older than the code is a stale backlog)? TODOs visible in the ingest digest? → findings for `/pm-tasks`

Don't run the full doctos/pm-tasks logic: one signal per issue is enough to route it.

## Step 5: The Kickoff Report

Use this structure, so every kickoff reads the same and doctos and pm-tasks can take its routed findings:

```markdown
# Kickoff: [Project Name]

**One-liner**: what this project actually is/does
**Stack (real)**: from manifests, not docs
**Activity**: last commit date · branch state · open PRs · uncommitted changes
**Status read**: active / dormant / abandoned mid-change / unclear

## Core modules
The 3-5 load-bearing pieces (from the import graph or entry-point analysis), one line each.

## Architecture sketch (optional, only when it helps)
One small diagram when the structure or a key flow is hard to grasp in prose; omit it otherwise.

## Where things stand
Recent work (last N commits summarized in human language), unfinished threads
(branches, uncommitted changes, WIP markers), and anything that blocks starting.

## Reality-check findings
| Doc claims | Code shows | Verify with | Severity |
|---|---|---|---|
| <claim> | <what the code shows> | <one-line grep or command> | <severity> |

(only mismatches; empty section means docs are trustworthy. "Verify with" is a one-line
grep/command the user can run to re-confirm the finding themselves: trust, but verifiable)

## Routed findings
**For /doctos**: docs issues found (one line each)
**For /pm-tasks**: task issues found (one line each)

## Suggested next actions
2-4 concrete options, most likely first. If routed findings exist, running
/doctos or /pm-tasks is usually among them.

**Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT** (+ one line when not DONE)
```

**On the architecture sketch.** Include it only when a diagram raises signal over the prose, never by default. Pick the SMALLEST view that makes the point, and match its shape to what is confusing: an import/call tree for "how do these modules depend on each other" (feed it straight from the `trs ingest --deps` graph), a file/folder tree for "how is this laid out", or a short flow for a request/data path. Use a Mermaid block or a plain ASCII tree, keep only the nodes the reader needs, and do not draw one just to have one. One diagram at most; if two would be needed, the prose is clearer.

**Checkpoint (optional).** Offer to save the report as `docs/JOURNAL/KICKOFF_<YYMMDD>.md`, the project's dated logbook (see doctos' standard structure). If previous `KICKOFF_*` or `STANDUP_*` entries exist there, read the latest first and note what changed since: a kickoff that diffs against its predecessor turns "where was I?" into a 10-second answer. JOURNAL convention: one file per day per type; a same-day re-run appends a timestamped section with Edit (mechanics in the doctos skill, `subfolders.md` § JOURNAL); past days are closed records, never edited.

## Boundaries

- **Read-only, with two writes, each only on the user's OK.** Kickoff never moves files, never reorganizes docs, never touches tasks. It reports and routes. The writes: (1) correcting verified factual errors in CLAUDE.md / AGENTS.md (see Reality check); (2) saving the report as the `docs/JOURNAL/KICKOFF_<YYMMDD>.md` checkpoint, appended with Edit when today's file exists (see Checkpoint).
- **Routes, doesn't duplicate.** One-line findings for doctos/pm-tasks: their full audits do the deep work. Kickoff findings are pointers, not diagnoses.
- **Works standalone.** The pipeline kickoff → doctos → pm-tasks is optional composition, not a dependency chain. Each skill functions alone.

## General principles

- **Code over claims.** When docs and code disagree, the code is the truth and the doc is the finding.
- **Surface the "where was I?".** Uncommitted changes, WIP branches, and half-done migrations are the most valuable things to report to someone resuming work.
- **Match the language.** Report in the language the user speaks to you.
- **Honest status reads.** "Dormant since March, one abandoned feature branch" is more useful than a neutral inventory. Say what the evidence supports.
