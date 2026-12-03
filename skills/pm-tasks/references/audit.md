# pm-tasks: AUDIT checks in full

Loaded from SKILL.md at AUDIT step 5. Key collisions and the protected zones stay in SKILL.md.

## Structural checks (report every issue found)

| Check | Problem | Suggestion |
|-------|---------|------------|
| **Location** | TASK_TODO.md at root instead of docs/ | "Move to docs/TASK_TODO.md" |
| **Naming** | File named TODO.md, BACKLOG.md, etc. | "Rename to TASK_TODO.md" |
| **Scattered backlogs** | Multiple task files (MIGRATION_TASKS.md, TODO.md + TASK_TODO.md) | "Consolidate into single TASK_TODO.md" |
| **Missing archive** | No TASK_COMPLETED/ folder | "Create docs/TASK_COMPLETED/ with README.md" |
| **Archive naming** | Files named 2026_04.md or 2026-04.md | "Rename to YYMM.md format (2604.md)" |
| **Archive location** | TASK_COMPLETED/ at root or lowercase | "Move to docs/TASK_COMPLETED/" |
| **Code blocks in archive** | Archive files contain ``` code fences | "Remove code blocks, use file/function references" |
| **Empty sections** | Priority groups in TASK_TODO.md with no tasks | "Clean up empty sections" |
| **Stale completed tasks** | Tasks marked [x] sitting in TASK_TODO.md | "Archive with /pm-tasks archive" |
| **Unevidenced completion** | A task marked done that no commit or journal entry backs (checked only for tasks about to be archived) | "Confirm it shipped before archiving: YYMM.md is a permanent record" |
| **No cross-reference** | TASK_TODO.md doesn't link to TASK_COMPLETED/ | "Add reference header" |
| **Missing README** | TASK_COMPLETED/ exists but no README.md | "Create README.md with format rules" |
| **README contamination** | README.md contains task checklists or progress tracking | "Extract tasks, clean README, add reference link" |
| **CHANGELOG contamination** | CHANGELOG.md has pending/completed task lists | "Extract tasks, keep CHANGELOG for release notes only" |
| **Agent-file contamination** | CLAUDE.md / AGENTS.md carry task checklists or progress logs | "Extract tasks: agent files are instructions, not backlogs" |
| **Markdown contamination** | Other .md files have `- [ ]`/`- [x]` task lists | "Run `/pm-tasks scan` for full sweep and centralization" |
| **Missing dates** | Tasks without `added:` tag | "Add `added: YYYY-MM-DD` to enable staleness tracking" |
| **Process activities mixed in** | Items that are real-world errands, not repo work (see "Project task vs process activity") | "N of M items look like process activities, not project tasks: separate into a checklist next to their record" |

## Staleness detection

After identifying pending tasks, check their `added:` dates. Flag tasks based on age:

| Age | Status | Action |
|-----|--------|--------|
| < 30 days | Fresh | No action |
| 30-60 days | Aging | Mention in report, still normal |
| 60-90 days | Stale | Flag with ⚠️. Ask user if still relevant |
| 90+ days | Dormant | Flag with 🔴. Suggest reviewing: still needed? re-scope? remove? |

Tasks without `added:` dates can't be age-checked. Report them separately and suggest adding dates.

For dormant tasks, the question isn't just "is this still needed?" Sometimes a task has been sitting because it's too vague, too big, or depends on something that changed. Suggest the user consider:
- Is this still relevant given how the project evolved?
- Should it be broken into smaller tasks?
- Should it be moved to a "Research & Ideas" section instead of active backlog?
- Should it just be removed?

## Duplicate and mergeable task detection

Read all pending tasks and analyze them for overlap. This is about finding tasks that touch the same area and would be better as one unified task. Look for:

**Exact or near duplicates:**
- Same component/file mentioned in different tasks
- Same feature described with different wording

**Mergeable tasks** (this is the high-value detection):
- Tasks that touch the same UI component: "change the login button style" + "add validation to login form" + "add loading state to login" → these could be one task: "Login form improvements"
- Tasks that touch the same module/service: "add rate limiting to auth" + "add retry logic to auth" → "Auth service hardening"
- Sequential tasks that make more sense together: "create user table" + "add user API endpoints" + "build user settings page" → might stay separate but should be noted as a sequence

**How to report:** group the overlapping tasks and name a suggested merged task (example: `references/report-formats.md`).

Ask the user which groups they want to merge. When merging:
- Keep the oldest task key (it may already be referenced elsewhere)
- Combine the sub-items from all merged tasks under the surviving header
- Update the `added:` date to the oldest date in the group
- Note in the surviving task that it absorbed others: `> Merged from UI-007, UI-012 on 2026-04-05`
