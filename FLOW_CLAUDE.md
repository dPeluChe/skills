# Flow: session & PR rituals (dPeluChe repos)

- Answer concisely.
- Resuming work → `/kickoff` (resume mode: lightweight delta, not the full audit).
- Closing a session → `/standup` micro (journal entry in `docs/JOURNAL/`).
- Closing a PR cycle → `/preship` (gates + evidence table), then the built-in `/ship` drives the PR.
- Changes ship through a PR (unless this CLAUDE.md says otherwise), body per `/preship`.
- Never `--no-verify` or `LEFTHOOK=0`: report the hook in the way, never bypass it.
- This repo's lint/typecheck/build/test commands live in the `## preship config` block of CLAUDE.md.
- Code: English, WHY-only comments (max ~3 lines, matching surrounding density), files within
  `loc_limit`, reuse before writing, never lower the bar to get green.
  Catalog: `/coding-standards`.
- UI: build to the `/ui-review` catalog (signs.md, surfaces.md, a11y.md); landings also get `/seo-review`; how screens link (orphans, dead ends, 404s) is `/screen-map`.
- Ports, Docker and processes: no tool default ports; every container, image, volume and
  network you create carries the project name and label; stop by recorded PID; stop or delete
  only what this project created, never global prunes (`/coding-standards`).
