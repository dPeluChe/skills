---
name: doctos
description: >
  Documentation hygiene for any project: audits .md files, keeps the root to README,
  CLAUDE, AGENTS, CONTRIBUTING, CHANGELOG, DESIGN and LICENSE, moves the rest into docs/ (ARCHITECTURE,
  FEATURES, GUIDES, RESEARCH, ARCHIVED, or the structure a repo declares), renames to
  UPPERCASE_SNAKE and archives obsolete docs. Trigger from informal prose and typos, slash or
  not: "limpia los docs", "ordena los docs", "revisa los md", "actualiza los docs", "los docs
  estan desactualizados", "estructura", "docs are a mess", "too many files at root", "doctos",
  or standardizing docs across projects. Not pm-tasks (task content: backlogs, TODOs,
  archiving); not kickoff (state analysis, not reorganization).
allowed-tools: Read, Glob, Grep, Bash, Edit, Write
---

# Doctos: Documentation Hygiene & Organization

Enforces a clean, consistent documentation structure across any project. Moves stray files into `docs/`, renames to standard conventions, archives obsolete content, and delegates task-related work to pm-tasks.

**Reference routing.** This file is the always-loaded core: the rules and the mode logic. The details load on demand, per mode or step:

| Load | When |
|---|---|
| `references/report-templates.md` | Writing any report or plan, or the `docs/README.md` INIT creates |
| `references/subfolders.md` | The classification table does not decide a file, or archiving (the archival note) |
| `references/clean.md` / `references/init.md` | Running that mode: its full steps and edge cases |
| `references/audit.md` | Running AUDIT, or CLEAN's first step (the audit), including the obsolete-document signals |
| `references/drift-tests.md` | AUDIT step 4 found a stale claim that is mechanical (command, hook, env var, version, file list, route) |
| `references/content-repos.md` | The repo-type check finds a content repo |

## The value-to-reread bar (what deserves to exist)

Structure is not enough: a tidy folder full of docs nobody rereads still costs tokens to scan and confuses readers. **A doc earns its place only if someone will reopen it AND no other source already shows what it says.** Apply this bar in every audit, alongside the structure and freshness checks. The referent shifts by repo type: in a code repo the other source is the code and tooling ("how to register a user" restates the command); in a content repo there may be NO other source, which is exactly when the document has the most value (a legal analysis is worth keeping precisely because nothing else shows it). Ask "is there another source that already shows this?", not "does the code show this?".

- **Keep**: decisions and their *why* (ADRs), hard-won fixes / past errors that were painful to solve (the historical record that stops the team re-suffering them), setup that is genuinely non-obvious, and anything a README should link as context.
- **Cut (flag for ARCHIVED/ or deletion)**: generic how-tos that restate what running the obvious command already teaches. The litmus test the user gave: *"how to register a user" is not worth documenting; a deployment guide is worth it ONLY if the deploy differs from just running the commands.* If a guide would be replaced by one line ("run `X`"), it is that one line: put it in the README, not a GUIDE.
- **Concise and functional beats complete**: verbose, generic or never-reopened docs are not neutral; humans reread them and agents re-scan them.

This is a judgement call, so doctos **flags** low-value docs as findings ("low reread value: generic how-to, consider README one-liner or delete") and lets the user decide; it never deletes prose on its own.

## Repo type: is the content the product?

Detect it first. **No dependency manifest at the root AND more than half the files are
documents** (`.md`, `.pdf`, `.docx`, `.odt`) means a **content repo** (a bylaw, contracts, a
corpus, a book): the documents ARE the product. There the default layout does not apply:
content stays organized by domain, `docs/` holds only meta, and folder names follow the
audience's language (`archivo/`, not `ARCHIVED/`). Details: `references/content-repos.md`.
Load it whenever the check says content repo.

## The declared structure: `.doctos.yml`

The layout below is the DEFAULT, not a law. A repo declares its own in a committed
`.doctos.yml` at the root (never gitignored: the structure travels with the clone), and doctos
audits against the declaration instead of the default:

```yaml
docs_root: docs                 # where documentation lives
naming: UPPERCASE_SNAKE         # see "The values of naming"
folders:                        # folder: what belongs in it
  ARCHITECTURE: architecture, schemas, decisions, technical trade-offs
  ARCHIVED: obsolete docs, each with an archival note
root_allowed: [CONTRIBUTING.md] # extra .md tolerated at the repo root
```

- **Verify it, do not obey it.** Report drift first: declared folders missing, existing folders
  undeclared, an absent `docs_root`. A config that lies makes a mess look sanctioned.
- **The folder descriptions are the routing table** for classifying stray files.
- **`docs/README.md` is derived** from it; when they disagree, `.doctos.yml` wins and the
  difference is a finding.
- **The root `README.md` points to it** with this block, a pointer and never a copy. INIT adds
  it; AUDIT reports its absence as a finding.

  ```markdown
  ## Documentation

  Structure declared in [`.doctos.yml`](./.doctos.yml), index in [docs/README.md](./docs/README.md).
  ```
- **The values of `naming`**, for the `.md` files inside `docs_root`:

  | Value | A file |
  |---|---|
  | `UPPERCASE_SNAKE` (default) | `API_REFERENCE.md` |
  | `kebab-case` | `api-reference.md` |
  | `lowercase` | `api.md`, `api_reference.md`, `api-reference.md`: no capitals |

  Folders are named as `folders:` writes them. Any other value is a finding: ask which one it means.
  **Names that other tools look up keep their case under every value**, and the audit never
  proposes to rename them: `README.md`, `CLAUDE.md`, `AGENTS.md`, `CONTRIBUTING.md`, `CHANGELOG.md`,
  `DESIGN.md`, `LICENSE`, `TASK_TODO.md`, `TASK_COMPLETED/`, `JOURNAL/` and its `STANDUP_*.md` and
  the folders another skill writes. Other files off the declared naming go in the report as one
  line with their count; rename them only when the user asks for it.
- **Precedence:** published-site guard > `.doctos.yml` > content-repo heuristic > default.
  Writing or adding the file is always one more confirmed line in a plan, never silent.

## The standard structure

Every project should converge to this layout:

```
proyecto/
├── README.md, CLAUDE.md, ...    ← only the files in "Root-level rules" below
│
└── docs/
    ├── README.md                ← documentation index + writing rules
    ├── TASK_TODO.md             ← (pm-tasks territory, don't touch content)
    │
    ├── TASK_COMPLETED/          ← (pm-tasks territory, don't touch content)
    │   ├── README.md
    │   └── YYMM.md
    │
    ├── ARCHITECTURE/            ← technical architecture, decisions, diagrams
    │
    ├── FEATURES/                ← active sprint specs, design docs, PRDs
    │
    ├── GUIDES/                  ← setup, deployment, onboarding, coding rules, testing
    │
    ├── RESEARCH/                ← investigation, analysis, benchmarks, comparisons
    │
    ├── JOURNAL/                 ← dated project-state log: kickoff snapshots, standup reports
    │
    └── ARCHIVED/                ← obsolete docs with archival note
```

## Naming conventions

These are non-negotiable **for code / docs repos**. Consistency across projects is the whole point. (Content repos are the exception: see "Repo type" above.)

| Element | Convention | Example |
|---------|-----------|---------|
| `docs/` directory | lowercase | `docs/` (never `DOCS/` or `Docs/`) |
| Subfolders inside docs/ | UPPERCASE | `ARCHITECTURE/`, `FEATURES/`, `GUIDES/` |
| Folders another skill writes | as that skill names them | `docs/designs/`, `docs/ux/`, `docs/design/` |
| Markdown files | UPPERCASE_SNAKE_CASE | `CODING_STANDARDS.md`, `API_REFERENCE.md` |
| The only exception | `docs/README.md` | Standard convention for index files |

Renaming rules for legacy names (`archived/`, `tasks_completed/`, `TODO.md`, `.txt` docs): `references/audit.md` § Renaming rules.

## Root-level rules

Only these files are allowed at the project root:

| File | Required? | Purpose |
|------|-----------|---------|
| `README.md` | Yes | Project overview, quick start, usage |
| `CLAUDE.md` | If using Claude Code | Instructions for Claude Code agent |
| `AGENTS.md` | If project has agents | Agent architecture and blueprints |
| `CONTRIBUTING.md` | Optional | Contribution guidelines |
| `CHANGELOG.md` | Optional | Release notes and version history |
| `LICENSE` | Optional | License file (no .md extension) |
| `CODE_OF_CONDUCT.md` | Optional | Community standards |
| `SECURITY.md` | Optional | Security policy |
| `README.<lang>.md` | Optional | Translated README, linked from the main one |
| `GEMINI.md`, `CLAUDE.local.md` and other agent instruction files | Optional | The agent only reads them at the root |
| `DESIGN.md` | Optional | Design guide in the open design.md format (design-guide skill); tools read it at the root |

**Everything else at root that is .md must move to docs/** (in a code / docs repo). Files like `REFACTOR_PLAN.md`, `DATABASE_LOCK_FIX.md`, `UI_UX_ANALYSIS.md`, `PROJECT-SUMMARY.md` at root are violations: they belong in the appropriate docs/ subfolder. Content repos are the exception (see "Repo type" above).

## Agent instruction files (CLAUDE.md, AGENTS.md)

Allowed at root, but with their own hygiene rules: these files load into EVERY agent session, so every extra line is a recurring token cost, and agents trust them blindly:

- **Lean**: instructions only, a map and not a manual. Long walkthroughs and background belong in `docs/GUIDES/` or `docs/ARCHITECTURE/` with a one-line pointer. Over 200 lines is a finding: name the sections to move and where each goes, longest first. What stays: the commands, the hard rules, and where to look for the rest.
- **No embedded code blocks**: reference scripts by path (`scripts/deploy.sh`) instead of pasting their content: pasted copies go stale silently and nobody notices until an agent follows the wrong version. A block found there is read first: what it does and who uses it. If it still matters it moves to `docs/` or becomes a tool in the tools folder; if not, it goes. Tools are listed, not shown: the agent file points to the tools folder's `README.md`, which lists each tool in one line (what, how to call it); a big folder gets a README per subfolder. `flowkit docs-health` flags code blocks in agent files and tools folders their README does not list. **Exception: the `## preship config` yaml fence** (`/preship` and flowkit's git hooks parse it from CLAUDE.md): never flag it as embedded code; it is structured config, not a pasted walkthrough. In a repo with `.repokit.yml` the block only keeps the keys that file has no place for (`merge_policy`, `reviewer`...): a command declared in both is a finding, and the copy in the block goes once nothing runs `flowkit gate` or its hooks, which read only the block.
- **No stale claims**: the stack, commands and structure they describe must match reality. Audit them with the same stale-claims check as any doc: a CLAUDE.md that names the wrong auth library actively sabotages every session.
- **One answer per question**: files loaded by different agents, or by the same one, cannot give different orders about the same thing. AUDIT reads them together (`references/audit.md`, step 7c).
- **No task tracking**: pending/completed lists belong in `docs/TASK_TODO.md` (pm-tasks' protected-zone rule covers these files too).

## Subfolder purposes

What belongs in each folder, with examples, the JOURNAL rules and the **archival note format**
every ARCHIVED/ file needs: `references/subfolders.md`. The classification table below
decides most moves; load the reference when it does not, or before archiving (CLEAN). Two rules that hold without loading it: JOURNAL/ entries are never
archived by age, and TASK_COMPLETED/ content belongs to pm-tasks (doctos may only rename the folder).

### Classification of root violations

When a .md file at root needs to move, classify it into the right subfolder:

| Content signals | Destination |
|----------------|-------------|
| Architecture, schema, design, stack, decisions, patterns | `ARCHITECTURE/` |
| Feature spec, PRD, requirements, phase plan | `FEATURES/` |
| Setup, deploy, install, workflow, conventions, testing, onboarding | `GUIDES/` |
| Research, analysis, benchmark, comparison, evaluation | `RESEARCH/` |
| Fix report, migration complete, old implementation, summary of past work | `ARCHIVED/` |
| Unclear / mixed content | Read the file to decide: if still ambiguous, ask the user |

## Published-site guard

If `docs/` contains `CNAME`, `index.html` or `_config.yml`, or `.github/workflows/` has a Pages
deploy workflow (`configure-pages`, `deploy-pages`, `jekyll`, `github-pages`, `mkdocs gh-deploy`),
then `docs/` is a **published site**: the whole run degrades to **findings only: do NOT
reorganize; fix in place**. Report every issue as usual, but never move, rename or restructure
anything under `docs/` (moves break live URLs), and mark the audit header with "docs/ is a
published site: findings only" so CLEAN inherits the restriction. Report this ONLY when the
guard fires; a "docs/ is not a published site" line states the default and is noise. The guard
holds in full AUDIT and in scoped runs alike.

## Modes

| Command | Mode | What it does |
|---------|------|-------------|
| `/doctos` | Audit | Scan project, report all issues, suggest fixes |
| `/doctos clean` | Clean | Execute fixes: move, rename, archive |
| `/doctos init` | Init | Create docs/ structure from scratch |

**Picking the mode from prose.** The user almost never types the slash, so the request itself
decides. Read the verb, not the topic:

| The user says | Mode |
|---|---|
| "revisa los docs", "como estan los md", "audita", any question about the state | AUDIT |
| "limpia", "ordena", "organiza", "muevelos", "arregla la estructura" | CLEAN |
| "no hay docs", "arma la estructura", "empieza la documentacion" | INIT |

**When the request is ambiguous ("estructura", "docs"), run AUDIT.** It is the only read-only
mode: it costs the user one extra sentence to then ask for the clean, while guessing CLEAN moves
files nobody agreed to move. CLEAN still shows its plan and waits for confirmation, so the
inference decides which report you produce, never whether something gets written.

## Scoped invocation (routed findings)

When doctos is invoked right after `/kickoff` or `/standup` handed it routed findings ("README claim X went stale", "3 loose .md at root"), don't run the full project audit: **verify the routed list and act on it only**:

1. Take each routed finding and verify it yourself (trust, but verify: the router saw a diff-scoped partial picture)
2. Fix the confirmed ones (with the usual confirmation for moves/renames)
3. Note anything adjacent you spotted while verifying, but don't expand into a full sweep
4. Report with the standard status line

This is what makes doctos usable *during* development: targeted work orders in minutes. The full audit remains the tool for periodic hygiene passes.

---

## Mode: AUDIT (default, no arguments)

Full, read-only scan of the project's documentation health. Load `references/audit.md` for the
steps, the renaming rules and the report wording, and `references/report-templates.md` for the
report format. The published-site guard above holds without loading either.

---

## Mode: CLEAN (`/doctos clean`)

Executes the audit's fixes. Load `references/clean.md` before planning: it has the steps, the
freshness verdict per moved file, inbound-reference repair and the edge cases. Rules that hold
without loading it:

- **Nothing moves before the user confirms the plan** (CLEAN plan format in
  `references/report-templates.md`, ending in "Proceed? (y/n)").
- **Published docs site** (the guard above fired): refuse every move or rename under `docs/`;
  only in-place content fixes. Say so in the plan.
- **Every move repairs its inbound references** (other docs, CLAUDE.md pointers, comments).
- `git mv` to keep history; on a name conflict, ask (merge, rename or skip).

---

## Mode: INIT (`/doctos init`)

Creates the structure from scratch, or standardizes an existing setup (CLEAN rules apply,
confirmation first). It writes only the folders the project needs (minimum `docs/README.md` +
`docs/GUIDES/`), `.doctos.yml`, the two-line pointer in the root `README.md` and `docs/README.md`
from its template. Steps: `references/init.md`. Load it before running INIT.

---

## Relationship with pm-tasks

Who owns what, row by row: `references/audit.md` § Boundary with pm-tasks. **Handoff pattern:** Doctos renames task-related folders/files to standard names, then tells the user to run `/pm-tasks` to audit the content. Doctos never reads, modifies, or interprets task content.

---

## General principles

- **Ask before every destructive action.** Moving and renaming files can break references. Always show the plan and get confirmation.

- **Don't create empty folders.** Only create subfolders that will have content. A brand new project doesn't need RESEARCH/ if there's no research yet. Create folders as needed, not speculatively.

- **Archive, never delete.** If a document is obsolete, move it to ARCHIVED/ with a note. Someone might need it later for context. The only exception is truly empty or duplicate files.

- **Classify thoughtfully.** When moving a file to docs/, read it first if the destination isn't obvious from the filename. A file called `IMPLEMENTATION.md` could be ARCHITECTURE/ (design doc), GUIDES/ (how-to), or ARCHIVED/ (past implementation). The content decides.

- **Respect sub-projects.** In workspaces with multiple projects, each sub-project owns its own docs/. Don't centralize sub-project docs at the workspace level.

- **Respect documented conventions: they outrank the default layout.** Before flagging a structural deviation (flat `docs/` with no subfolders, `CHANGELOG.md` living in `docs/`, a specific file location), check whether the repo DOCUMENTS it on purpose (a numbered rule in CLAUDE.md, a note in `docs/README.md`, a CONTRIBUTING convention). If it does, that is an intentional choice, not debt: do NOT flag it, or at most note it once as "intentional per <ref>, respected". doctos standardizes repos that have no opinion; it does not override repos that have one. A skill that fights a documented convention makes the maintainer decline its findings by hand every run: exactly the friction it exists to remove.

- **Language matching.** If the project's docs are in Spanish, keep Spanish. Don't translate filenames or content. But do standardize the casing: `arquitectura-tecnica.md` → `ARQUITECTURA_TECNICA.md`.

- **Never clobber, always Edit.** When touching an existing file (adding an archival note, fixing a link, updating an index), use targeted edits with exact match on the current content: never rewrite the whole file from memory. A full rewrite silently drops entries you didn't notice; a failed exact-match edit fails loudly, which is the safe direction.

- **End every report with a status line.** `**Status: DONE**` clean; `DONE_WITH_CONCERNS` (+ one line why); `BLOCKED`; `NEEDS_CONTEXT` when only the user can decide. Standard terminal vocabulary that other skills and scripts can consume.

- **Surface everything.** The audit should catch every issue in one pass. The user shouldn't need to run it twice to find new problems.
