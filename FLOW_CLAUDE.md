# Flow: session & PR rituals (dPeluChe repos)

- Resuming work → `/kickoff` (resume mode: lightweight delta, not the full audit).
- Closing a session → `/standup` micro (journal entry in `docs/JOURNAL/`).
- Closing a PR cycle → `/preship` (gates + evidence table), then the built-in `/ship` drives the PR; without it, preship merges per repo policy.
- Agents NEVER use `--no-verify` or `LEFTHOOK=0`. If a hook gets in the way,
  report it, bypassing is not an option.
- This repo's commands (lint/typecheck/build/test) live in its own
  `## preship config` block in CLAUDE.md, hooks and `/preship` read them from there.
- Code comments: WHY only, max ~3 lines; logic explanations go to docs/ with a one-line pointer.
- Code is written in English: file names, identifiers (functions, variables) and comments.
  English is the codebase's base language; flag non-English in review, never switch mid-file.
  (Judgment, not a linter: domain terms and established names are fine.)
- Files stay within `loc_limit` code lines (400-500, comments excluded); split by responsibility.
  Barrels (`index.ts` that only re-exports) only at a library or UI kit root.
- Never lower the bar to get green: no new suppressions, `any`, skipped tests or relaxed
  thresholds (`flowkit floor-guard` checks the branch). Full catalog: `/coding-standards`.
- No tool default ports (moved ones stay; new ones: block of 100 from 7100); compose sets `name:`; stop by recorded PID.
