# Contributing

Issues and pull requests are welcome: a skill that misfires, a trigger phrase it missed, a
flowkit check that got in the way, a fix. This repo is maintained by one person, so a small
PR that shows its evidence gets merged faster than a big one that asks for trust.

## Before you start

- **Bugs and misfires:** open an issue with the prompt you used, what the skill did and
  what you expected. A trigger phrase that did not fire is a bug.
- **A new skill:** open an issue first. Skills here earn their place by solving a problem
  that came back again and again in real work; the issue is where that case gets made.
- **Agents** working in the repo follow [AGENTS.md](./AGENTS.md), which holds the same rules
  in short form.

## Setup

You need macOS or Linux with bash, plus `shellcheck`, `gitleaks` and `lefthook` (CI installs
them with Homebrew on macOS and from release binaries on Linux). Running evals also needs the `claude` CLI.

```bash
git clone https://github.com/dPeluChe/skills.git
cd skills && make install     # links the skills into ~/.claude and ~/.agents, flowkit into ~/bin
bash scripts/test-hooks.sh    # the whole suite
```

`make install` links your working tree, so the branch you have checked out is what your agents
load. Work in a branch or a worktree and switch back to `main` when you finish.

## Rules the suite and review enforce

- **No em dashes**, in files or in PR text. `flowkit text-scan <file>` counts them.
- **English** for code, docs and skill bodies. Spanish trigger phrases belong in the
  description, because users trigger skills in their own language. Guides and design notes in
  `docs/` are English; the task files (`TASK_TODO.md`, `TASK_COMPLETED/`) and the journal
  (`JOURNAL/`) stay in the owner's language (Spanish here) and are never translated.
- **Shell runs on macOS bash 3.2** and passes shellcheck: no `mapfile`, no associative arrays.
- **Comments explain why**, in three lines at most. Most code needs none.
- **No personal data, client names or secrets.** The public repo is the deliverable. Examples and eval fixtures use sample names (`Acme`, `Example Co`, `Ana Ruiz`); `17-skills-markdown.sh` fails when `skills/`, `evals/` or `template/` has a term listed, hashed, in `scripts/tests/public-terms.sha256` (add one with `python3 scripts/lib/public_terms.py --hash "<term>"`) or a personal home path.
- **Files stay under 500 code lines.** Split by responsibility before one gets there.
- PRs never edit VERSION; user-facing changes add a changelog.d/ fragment ([docs/GUIDES/RELEASE.md](./docs/GUIDES/RELEASE.md)).

## Changing a skill

1. Edit `skills/<name>/SKILL.md` or its `references/`. Read
   [docs/GUIDES/SKILL_AUTHORING.md](./docs/GUIDES/SKILL_AUTHORING.md) first: it lists the checks
   the suite runs and the writing habits that hold up in evals.
2. Run the skill's eval cases with and without the skill, three runs each
   ([docs/GUIDES/SKILL_EVALS.md](./docs/GUIDES/SKILL_EVALS.md)):

   ```bash
   claude plugin eval . --tag <skill> --runs 3 -j 3 --model sonnet --scaffold --trust-plugin
   ```

3. If the change adds a behavior, add a case under `evals/` that fails without it.

## Adding a skill

Start from [`template/`](./template/): `SKILL.md`, a reference and `evals/` with a behavior and a
negative case to copy into `evals/`. The suite (`scripts/tests/15-skills-meta.sh`) fails until the
skill has all of these:

- `name` equal to the folder, a `description` under 1024 characters with the phrases users
  really say, and `allowed-tools`.
- A behavior eval case tagged with the skill's name, and a negative case tagged
  `[<skill>, negative]` where the skill must stay silent.
- The skill's name in `evals/no-skill-on-bugfix/graders/no-skill.md`.
- A row in both `README.md` and `README.es.md`.
- A `skill:<name>` label on GitHub (`gh label create "skill:<name>" --color c5def5
  --description "Skill <name>"`), so its issues can be filtered from the first report. The suite
  cannot check this one.

Also the skill's name in the descriptions of `.claude-plugin/plugin.json` and
`.claude-plugin/marketplace.json`, and the count written in both READMEs,
`docs/GUIDES/FLOWKIT.md` and the marketplace description: the suite fails while any of them
misses the skill or names another number.

## The pull request

Say what changed and why, then show the evidence: the commands you ran and what they printed,
eval scores with and without the skill, a screenshot if a page changed. A list of touched files
is not a description. CI runs the full suite on macOS, and a PR merges once it is green and
reviewed.

By contributing you agree that your work is released under the repo's [MIT license](./LICENSE).
