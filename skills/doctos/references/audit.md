# AUDIT mode: steps and report wording

Loaded from SKILL.md when AUDIT runs (full or as the first step of CLEAN). The guards it relies
on (repo type, `.doctos.yml`, published site) are defined in SKILL.md and hold without this file.

## Steps

0. **Detect repo type first** (SKILL.md, "Repo type"): check for a root dependency manifest and the document-to-file ratio. If it is a content repo, do NOT propose the default layout or UPPERCASE English folders; report hygiene findings against the repo's own domain structure and use readable localized names. State "content repo: findings against its own structure, default layout not imposed" in the header so CLEAN inherits it.
0a. **Read `.doctos.yml` if it exists** (SKILL.md, "The declared structure"): run the drift check first (declared folders missing, existing folders undeclared, absent `docs_root`) and report it, then audit against the declaration instead of the default layout. State "declared structure: auditing against .doctos.yml" in the header so CLEAN inherits it. When the file is absent, note it once and offer to write it with the defaults.
1. **List all .md files at project root**: identify which are allowed vs violations
1a. **Published-site guard**: apply the guard in SKILL.md before planning any move.
2. **Scan docs/ folder**: check subfolder names, file names, structure
3. **Check naming conventions**: find lowercase folders, inconsistent file names, .txt docs. With a `naming:` in `.doctos.yml`, that value is the convention, and the names SKILL.md protects ("The values of `naming`") are never in the list
3b. **Broken references**: run `flowkit docs-health` when flowkit is installed; each line it prints (a relative link to nothing, a docs/ file git ignores so it never reaches the repo, a `make` target the Makefile lacks, a code block in CLAUDE.md or AGENTS.md) is a finding with its location; its notes on tools folders whose README misses a tool are findings for the agent-files rule above. Exit 2 = not run, say so. With repokit instead, `repokit docs`: exit 1 lists the dead links, and its notes (paths and commands that are not here) are read before they count, because in a workspace they often name another repo. With neither, skip it and say so rather than guessing
3c. **Agent instruction files**: `wc -l CLAUDE.md AGENTS.md`; over 200 lines is a finding with the sections to move (SKILL.md, Agent instruction files). A file that only imports another (`@AGENTS.md`) counts as the one it imports
4. **Detect obsolete documents.** Start where the latest `docs/JOURNAL/` `KICKOFF_*`/`STANDUP_*`
   entries point: recently moved areas are where docs lie first. Signals:
   - **Age**: not modified in 90+ days (`git log -1 --format=%as -- <file>`); `docs/JOURNAL/` is excluded.
   - **Low reread value** (SKILL.md's bar): "low reread value: [generic how-to / restates the
     command / never reopened], consider README one-liner or ARCHIVED/". Decision records,
     hard-won fixes and non-obvious setup stay regardless of length.
   - **Stale claims**: spot-check each doc's boldest claims (tech absent from the manifest, files
     or routes that no longer exist, counts that no longer match). A mechanical one (command,
     hook, env var, version, file list, route) also gets a drift test from `references/drift-tests.md`.
   - **Derived artifact older than its source**: same base name, other extension (`X.pdf` vs
     `X.md`, generated `.d.ts` or OpenAPI vs source); compare mtime and size and word it as
     "`X.pdf` is 13 months older than `X.md`: stale export".
   - **Coverage gaps**: recent shipped work (last ~20 commits) no doc mentions: "undocumented: X"
     with a suggested destination.
5. **Check for task-related issues**: if task folders/files use non-standard names, flag for renaming and suggest running `/pm-tasks` after
6. **Check docs/README.md**: does it exist? does it have documentation rules?
7. **Audit agent instruction files**: apply the CLAUDE.md / AGENTS.md hygiene rules (SKILL.md, "Agent instruction files"): flag embedded code blocks, stale tech claims, and task tracking inside them
7b. **Essay-comments in code (in passing, no full sweep)**: comment blocks over ~3 lines that narrate the logic, noticed while verifying other findings, are findings too: report each with a suggested docs/ destination (usually ARCHITECTURE/ or GUIDES/) so the block shrinks to a one-line WHY pointer in code
7c. **Instruction files against each other**: read together every file an agent loads in this repo: `CLAUDE.md`, `AGENTS.md`, `GEMINI.md`, `CLAUDE.local.md`, `.cursor/rules/`, `.github/copilot-instructions.md`, and what they import with `@`. Two orders on the same question that cannot both be obeyed (the test command, who may merge, the line limit, the language, worktree or not) are one finding: `file:line` and the words of each side, and which one to keep, decided by what the repo has (the script that exists, the config file). An order to use a tool the repo already replaced is one too. Not a contradiction: a file that only imports another (`@AGENTS.md`), the same rule in other words, and a narrower rule for one folder. The user picks; AUDIT edits nothing
8. **Report everything.** Wording rules so the report reads clearly to someone who doesn't know doctos's model:
   - **Always use literal paths**, not the bare word "docs". "3 files loose in `docs/`" is ambiguous (the folder? documentation in general?); write "3 files directly inside `docs/`, not yet sorted into a subfolder (ARCHITECTURE/GUIDES/…)". Name the actual files.
   - `docs/` in a finding ALWAYS means the literal `docs/` directory at the repo root: never "documentation" as a concept. If you mean the concept, write "the documentation".
   - Only report findings, not clean checks: a line confirming a rule already holds ("root is clean", "docs/ is not a published site") is noise: omit it. The report is a list of what to fix, not a checklist of what passed.

Use the **AUDIT report format** in `references/report-templates.md` (load it at this step). It groups findings into Root violations, Naming issues, Task-related renaming, Missing structure, Potentially obsolete, and a Summary table with a total.

## Renaming rules

For the default naming. In a repo that declares another one, none of the changes of case below apply.

- `archived/` or `Archived/` or `ARCHIVE/` or `archives/` → `ARCHIVED/`
- `tasks_completed/` or `COMPLETED_TASK/` or `TASKS_COMPLETED/` → `TASK_COMPLETED/`
- `features/` → `FEATURES/`
- `task_todo.md` or `TODO.md` → `TASK_TODO.md`
- `agents.md` (lowercase) → `AGENTS.md`
- `arquitectura-tecnica.md` → `ARCHITECTURE/ARQUITECTURA_TECNICA.md` (move + rename)
- `project_evolution.md` → `PROJECT_EVOLUTION.md`
- `.txt` docs files → convert to `.md`

## Boundary with pm-tasks

| Responsibility | Doctos | pm-tasks |
|---------------|--------|----------|
| Folder/file naming | Renames `tasks_completed/` → `TASK_COMPLETED/` | N/A |
| Folder/file content | Never touches task content | Manages task lifecycle |
| Moving .md to docs/ | Yes | No |
| Archiving old docs | Yes (to ARCHIVED/) | No |
| Archiving completed tasks | No | Yes (to TASK_COMPLETED/) |
| Task checkboxes in random .md | No (that's pm-tasks scan) | Yes, extracts and centralizes |
| docs/README.md | Creates with structure rules | N/A |
