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

## Reviews

A review looks at the repo, or at one skill, from one perspective (code, design, SEO,
security) and files what it finds. It does not change code. Two index issues show the
shape: [#178](https://github.com/dPeluChe/skills/issues/178) (`revision-2026-12-02`) and
[#253](https://github.com/dPeluChe/skills/issues/253) (`revision-2026-12-09`, findings
#239 to #250).

1. **Pin the commit.** Review `main` and write down the SHA. Link files with a permalink
   to that full SHA
   (`https://github.com/dPeluChe/skills/blob/<sha>/<path>#L<start>-L<end>`, or `#L<n>`
   for a single line).
2. **Check what already exists.** Search open and closed issues before filing, and cite a
   related one instead of opening a duplicate.
3. **One issue per problem.** Group findings that share a fix. Leave nitpicks out, or
   collect them on the index issue.
4. **Issue format.** Title `<skill or area>: <problem>`. The body uses these headings, in
   order. The headings stay in Spanish, which is how issues in this repo are already written:
   - `Contexto`: where it lives, with permalinks.
   - `Problema`: what is wrong, with evidence (a repro, a measurement, a quote).
   - `Impacto`: what goes wrong for the user or the agent.
   - `Propuesta`: the change you suggest.
   - `Criterios de aceptación`: a checklist that says when it is fixed.

   Close with an italic line that names the review and the short SHA. The design review
   closed like this:

   ```text
   _Revisión de diseño 2026-12-09, sobre `7cb15a9`._
   ```

   Another perspective swaps in its type (`profunda` on #178, `de diseño` on #253).
5. **Labels.** Every finding gets:
   - one `skill:<name>` for each skill it touches, or an `area:<name>` when it is about a
     part of the repo that is not a skill (`flowkit`, `docs`, `evals`, `hooks`, `ci`).
     Use both when it touches a skill and another part.
   - a type: `bug`, `enhancement` or `documentation`;
   - a priority: `P0` critical, `P1` high, `P2` medium;
   - `revision-YYYY-MM-DD`.
   If that skill, area or review has no label yet, create it first, in the group color:
   `skill:` is `c5def5`, `area:` is `bfdadc`, `revision-` is `0e8a16`.
6. **Index issue.** Open one issue titled `Revisión <type> <date>: índice de hallazgos`,
   with the review label and `documentation`. It holds a short summary, the findings as a
   checklist grouped by priority, what was run, what was not run, and what was out of
   scope. It does not need a skill, area or priority label.
7. **Private findings.** When a finding is personal data, a client name or a secret, write
   it in general terms: no names, no quotes and no permalink to those lines. The owner
   gives the detail directly to whoever fixes it.
8. **No em dashes** in the title or the body.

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

- **No em dashes**, in files, issues or PR text. `flowkit text-scan <file>` counts them.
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
