# AUDIT mode: steps and report wording

Loaded from SKILL.md when AUDIT runs (full or as the first step of CLEAN). The guards it relies
on (repo type, `.doctos.yml`, published site) are defined in SKILL.md and hold without this file.

## Steps

0. **Detect repo type first** (SKILL.md, "Repo type"): check for a root dependency manifest and the document-to-file ratio. If it is a content repo, do NOT propose the default layout or UPPERCASE English folders; report hygiene findings against the repo's own domain structure and use readable localized names. State "content repo: findings against its own structure, default layout not imposed" in the header so CLEAN inherits it.
0a. **Read `.doctos.yml` if it exists** (SKILL.md, "The declared structure"): run the drift check first (declared folders missing, existing folders undeclared, absent `docs_root`) and report it, then audit against the declaration instead of the default layout. State "declared structure: auditing against .doctos.yml" in the header so CLEAN inherits it. When the file is absent, note it once and offer to write it with the defaults.
1. **List all .md files at project root**: identify which are allowed vs violations
1a. **Published-site guard**: apply the guard in SKILL.md before planning any move.
2. **Scan docs/ folder**: check subfolder names, file names, structure
3. **Check naming conventions**: find lowercase folders, inconsistent file names, .txt docs
3b. **Broken references**: run `flowkit docs-health` when flowkit is installed; each line it prints (a relative link to nothing, a docs/ file git ignores so it never reaches the repo, a `make` target the Makefile lacks) is a finding with its location. Exit 2 = not run, say so. Without flowkit, skip it and say so rather than guessing
4. **Detect obsolete documents.** Load `references/obsolete-signals.md` for how to detect and
   word each signal: **age** (90+ days, `docs/JOURNAL/` excluded), **low reread value**,
   **stale claims** (spot-check each doc's boldest claim against the code; a stale claim that
   is mechanical, such as a command, hook, env var, version, file list or route, also gets a
   proposed drift test from `references/drift-tests.md`), **derived artifact
   older than its source** (`X.pdf` vs `X.md`, generated vs source), **coverage gaps** (recent
   shipped work no doc mentions). Start where the latest `docs/JOURNAL/` entries point.
5. **Check for task-related issues**: if task folders/files use non-standard names, flag for renaming and suggest running `/pm-tasks` after
6. **Check docs/README.md**: does it exist? does it have documentation rules?
7. **Audit agent instruction files**: apply the CLAUDE.md / AGENTS.md hygiene rules (SKILL.md, "Agent instruction files"): flag embedded code blocks, stale tech claims, and task tracking inside them
7b. **Essay-comments in code (in passing, no full sweep)**: comment blocks over ~3 lines that narrate the logic, noticed while verifying other findings, are findings too: report each with a suggested docs/ destination (usually ARCHITECTURE/ or GUIDES/) so the block shrinks to a one-line WHY pointer in code
8. **Report everything.** Wording rules so the report reads clearly to someone who doesn't know doctos's model:
   - **Always use literal paths**, not the bare word "docs". "3 files loose in `docs/`" is ambiguous (the folder? documentation in general?); write "3 files directly inside `docs/`, not yet sorted into a subfolder (ARCHITECTURE/GUIDES/…)". Name the actual files.
   - `docs/` in a finding ALWAYS means the literal `docs/` directory at the repo root: never "documentation" as a concept. If you mean the concept, write "the documentation".
   - Only report findings, not clean checks: a line confirming a rule already holds ("root is clean", "docs/ is not a published site") is noise: omit it. The report is a list of what to fix, not a checklist of what passed.

Use the **AUDIT report format** in `references/report-templates.md` (load it at this step). It groups findings into Root violations, Naming issues, Task-related renaming, Missing structure, Potentially obsolete, and a Summary table with a total.

## Renaming rules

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
