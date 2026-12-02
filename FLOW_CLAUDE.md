# Flow: session & PR rituals (dPeluChe repos)

- Resuming work → `/kickoff` (resume mode: lightweight delta, not the full audit).
- Closing a session → `/standup` micro (journal entry in `docs/JOURNAL/`).
- Closing a PR cycle → `/preship` (gates + evidence table), then the built-in `/ship` drives the PR; without it, preship merges per repo policy.
- Every change goes through a PR from its own branch: never commit or merge straight into the
  default branch (only a repo whose CLAUDE.md says so works on main). The PR body says what
  changed and why, with evidence: commands run and their result, tests or evals, a screenshot
  for UI. A list of touched files is not a description.
- Agents NEVER use `--no-verify` or `LEFTHOOK=0`. If a hook gets in the way,
  report it, bypassing is not an option.
- This repo's commands (lint/typecheck/build/test) live in its own
  `## preship config` block in CLAUDE.md, hooks and `/preship` read them from there.
- Code comments: WHY only, max ~3 lines; logic explanations go to docs/ with a one-line pointer.
- Code is written in English: file names, identifiers (functions, variables) and comments.
  English is the codebase's base language; flag non-English in review, never switch mid-file.
  (Judgment, not a linter: domain terms and established names are fine.)
- Files stay within `loc_limit` code lines (400-500, comments excluded): check a file's size
  before adding to it, and split by responsibility before it crosses, not at review time.
- Reuse before writing: search for the component, hook, function or class that already exists
  and extend it (a variant, a parameter); no `New`/`V2`/`Old` twins. Code the change leaves
  unused, deprecated paths with no callers and tests for removed code go in the same PR.
  Barrels (`index.ts` that only re-exports) only at a library or UI kit root.
- Never lower the bar to get green: no new suppressions, `any`, skipped tests or relaxed
  thresholds (`flowkit floor-guard` checks the branch). Full catalog: `/coding-standards`.
- UI: no native `alert`/`confirm`/`prompt` (the project's modal or dialog) and no native
  `title` tooltips (the project's tooltip, positioned to stay on screen); icon buttons carry a
  tooltip and an `aria-label`; an icon and its label never say the same thing ("+ User", or one
  user-plus icon, not a plus icon next to "Add user"); no emoji in UI; tables are zebra-striped
  and every table, list or search shows an empty state that says why and what to do.
- No tool default ports (moved ones stay; new ones: block of 100 from 7100); compose sets `name:`; stop by recorded PID.
