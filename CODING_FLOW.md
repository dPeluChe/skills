# Coding flow: session and PR rules for any coding agent

- Replies: concise, result or next step first (commands, paths); no opener, no recap of steps the user saw unless asked; errors as cause + fix; one side note, last.
- Resuming work → `/kickoff` (resume mode).
- Closing a session → `/standup` micro (journal entry in `docs/JOURNAL/`).
- Closing a PR cycle → `/preship` (gates + evidence table), then the built-in `/ship` drives the PR.
- Changes ship through a PR (unless this CLAUDE.md says otherwise), body per `/preship`.
- Never `--no-verify` or `LEFTHOOK=0`: report the hook in the way.
- This repo's lint/typecheck/build/test commands live in `.repokit.yml`, or in the `## preship config` block of CLAUDE.md.
- A skill or a hook failed or could be better → `repokit feedback [--skill <name>] "..."`, if installed.
- Code: English, WHY-only comments (max ~3 lines, matching surrounding density), files within
  `loc_limit`, reuse before writing, never lower the bar to get green.
  Catalog: `/coding-standards`.
- UI: build to the `/ui-review` catalog (signs.md, surfaces.md, a11y.md); landings also get `/seo-review`; how screens link is `/screen-map`.
- Ports, Docker, processes: no tool default ports; name and label (`project=<name>`) every
  container, image, volume and network you create; stop by recorded PID, or by the project's port
  once its cwd is this repo, never kill by name or pattern; delete only what this project
  created, never a global prune (`/coding-standards`).
