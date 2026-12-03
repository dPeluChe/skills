# Flow: session & PR rituals (dPeluChe repos)

- Resuming work → `/kickoff` (resume mode: lightweight delta, not the full audit).
- Closing a session → `/standup` micro (journal entry in `docs/JOURNAL/`).
- Closing a PR cycle → `/preship` (gates + evidence table), then the built-in `/ship` drives the PR; without it, preship merges per repo policy.
- Changes ship through a PR, never committed or merged straight into the default branch (unless
  this CLAUDE.md says so). The PR body follows `/preship`: what and why, plus evidence (commands
  and results, tests, a screenshot for UI); a list of touched files is not a description.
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
- Reuse before writing: extend the component, hook, function or class that exists, no
  `New`/`V2` twins (CS-04); remove what the change leaves dead in the same PR (CS-19). Barrels (`index.ts` that only re-exports) only at a library or UI kit root.
- Never lower the bar to get green: no new suppressions, `any`, skipped tests or relaxed
  thresholds (`flowkit floor-guard` checks the branch). Full catalog: `/coding-standards`.
- UI: no native alert/confirm/prompt or `title` tooltips (project modal and tooltip); icon and
  label never repeat ("+ User"); zebra tables with empty state and paging; skeletons while
  loading; destructive actions confirm; busy buttons lock; errors where they happen; no
  inline styles (project classes); lazy images under 500 KB; landings have one h1; only the
  page scrolls, vertically (no X scrollbars, no scroll boxes inside it); landings never use
  the fonts every agent picks (Inter, Geist, Space Grotesk...): a Google font with a reason.
  Landings also: llms.txt, motion with a job, Lighthouse 90+ (perf 80+ mobile), react-doctor
  90+ when React. Apps and dashboards: density and states first, motion only on actions.
  Catalog: `/ui-review` (UI-17, UI-21..32 and the judgment list).
- No tool default ports (moved ones stay; new ones: block of 100 from 7100); compose sets `name:`; stop by recorded PID.
