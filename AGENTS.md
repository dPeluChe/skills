# AGENTS.md

Instructions for any coding agent working in this repo (Claude Code reads them through
`CLAUDE.md`). Human contributors: [CONTRIBUTING.md](./CONTRIBUTING.md) covers the same ground
with the why.

## What this repo is

Agent skills plus **flowkit**, the CLI that installs them and wires centralized git hooks into
other repos. The README has the list of skills and what each one does.

| Path | What lives there |
|---|---|
| `skills/<name>/` | One skill: `SKILL.md` (frontmatter + body), `references/` loaded on demand |
| `bin/flowkit`, `scripts/` | The CLI: `scripts/install.sh` dispatches, helpers in `scripts/lib/` |
| `scripts/tests/` | The suite, run by `scripts/test-hooks.sh`, one file per area |
| `hooks/` | `lefthook-base.yml` served to wired repos as a remote, plus the harness guards |
| `evals/` | `claude plugin eval` cases: one folder per case, shared graders in `evals/_graders/` |
| `CODING_FLOW.md` | Session and PR rules that the installer links into every wired repo; they apply here too |
| `opencode.json` | Lets opencode load the skills straight from a clone (`skills: ["./skills"]`) |
| `template/` | Starting point for a new skill: `SKILL.md`, a reference, a behavior and a negative eval |
| `docs/` | Guides, design notes, journal and tasks; structure declared in `.doctos.yml` |

## Rules

- **Pull requests only.** `main` is protected; branch, open a PR with evidence (commands and
  their output, eval scores), merge after CI is green. Never `--no-verify` or `LEFTHOOK=0`.
- **Leave the main checkout on `main`.** On an installed machine the skills folder is
  symlinked from this working tree, so whatever branch is checked out is what every agent
  loads. Do branch work in a worktree, or switch back to `main` as soon as you finish.
- **No em dashes** in any file or message, except inside `humanize`, where they are the subject,
  and the journal, which is a closed record.
- **English** in skill bodies, code and docs. Spanish trigger phrases go in descriptions;
  Spanish prose lives in its own reference or in `README.es.md`. Exception: the task files
  (`docs/TASK_TODO.md`, `docs/TASK_COMPLETED/`) and the journal (`docs/JOURNAL/`) stay in the
  owner's language, Spanish here; never translate them.
- **Shell targets macOS bash 3.2**: no `mapfile`, no associative arrays; it has to pass
  shellcheck (the lint command is in the `## preship config` block of `CLAUDE.md`).
- **Comments say why, not what**: at most three lines, matching the density of the surrounding
  code.
- **No personal identity, client names or secrets** hardcoded anywhere: this repo is public.
- **Files under 500 code lines**; split by responsibility before a file crosses.
- PRs never edit VERSION; user-facing changes add a changelog.d/ fragment (`docs/GUIDES/RELEASE.md`).
- A review (code, design, SEO, security) files issues and changes no code; format, labels
  and index in `CONTRIBUTING.md` > Reviews.

## Before a PR

- `bash scripts/test-hooks.sh` passes (on macOS, put `/bin:/usr/bin` first in `PATH` if GNU
  tools shadow the BSD ones).
- A skill change comes with an eval run at `--runs 3`, with and without the skill
  (`docs/GUIDES/SKILL_EVALS.md`); put the scores in the PR body.
- A new skill is registered everywhere the suite checks: see "Adding a skill" in
  `CONTRIBUTING.md`.
- `README.md` and `README.es.md` change together.

Session and PR rules for every coding agent: read ~/.agents/skills/CODING_FLOW.md and follow it.
