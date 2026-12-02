## 18:00 · Skills round: new skills, rules while developing, UI house rules

**Delta**
- New skills, each with its own flowkit check and evals measured with and without the skill:
  - design-guide with `flowkit design-health` (#130).
  - ui-review with `flowkit ui-scan` (#131).
  - humanize with `flowkit text-scan`, replacing writer (#133).
  - deps-review with `flowkit deps-scan`, scoring 1.00 vs 0.81 without the skill (#135).
  - grill, after mattpocock's grilling, scoring 1.00 vs 0.83 (#139).
  - changelog (#129), plus `flowkit workspace-health` (#132).
- social-posts archived out of the public repo (#134). The old field-test backlog PR was rebased and merged (#108).
- coding-standards:
  - CS-04 is now "reuse before writing" across TS, Python and Rust.
  - CS-19 (new) covers dead and deprecated code.
  - CS-07 now covers uncollected tests and skips without a reason.
  - New eval scores 1.00 vs 0.60 without the skill. The audit case holds 1.00 on Haiku, Sonnet and Opus (#136).
  - Exceptions to a rule now go to "Checked, not findings" instead of the findings table.
- FLOW_CLAUDE.md (read in every session of every repo):
  - Changes ship only through PRs, and the PR body carries evidence.
  - File size and reuse are checked while developing, not at preship.
  - Short UI house rules with a pointer to the catalog.
  - preship now creates a branch when on the default branch (#137).
- ui-scan, UI-21 to UI-29:
  - Native title tooltips; an icon and label that say the same thing.
  - Tables without zebra rows or an empty state.
  - Images without lazy loading, images over 500 KB, hardcoded inline styles.
  - Icon tile card grids, and "how it works" step strips (#137, #140, #141).
  - The judgment list adds destructive confirms, busy buttons, modals, inline errors, table numbers, skeletons and landing SEO.
- standup: the handoff is now a structured brief, scoring 0.89 vs 0.44, and the staging token never leaked. The journal follows the repo's own scheme (#138).
- SKILL_AUTHORING gains rules for writing the body: state the positive, hunt no-ops, leading words, invocation choice (#142, open).

**Impact**
- The workspace root `CLAUDE.md` row for `skills/` still says "8 agent skills" and lists writer and social-posts. Today there are 13, from changelog to ui-review.
- TASK_TODO: the `flowkit hooks` item that wipes the local jobs in `lefthook.yml` no longer reproduces in a temp repo. The "anti-slop de UI" part of the SKILLS_ECOSYSTEM proposal shipped as ui-review.

**Retro**
- Running evals only on the branch checked out in the main checkout serves that branch to every agent while they run. A worktree-aware eval runner would remove that window. Routed as a suggestion.
- Fixture traps must actually be in use, or the trap is a real finding (#136). Noted in the PR, no new rule.

**Routed**
- `/doctos`: the workspace root CLAUDE.md skills row (owner's file, uncommitted edits present).
- `/pm-tasks`: close the `flowkit hooks` lefthook item; mark the UI anti-slop part of the SKILLS_ECOSYSTEM proposal done.
