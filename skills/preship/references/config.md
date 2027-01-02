# Preship config: schema and key semantics

## `.repokit.yml`: the commands

When the repo has this file, its commands come from here and the block below keeps only the keys
it has no place for: `merge_policy`, `reviewer`, `release_prefix`, `branch_cleanup`,
`deploy_check`, `simplify`. `hooks_skip` is for flowkit's hooks only: repokit does not read it.

```yaml
checks:                    # name: command, run with sh at the root of the repo
  lint: npm run lint
  test: npm test
  smoke:
    run: node scripts/api-smoke.mjs
    when: "api/**"         # a required proof: only when a changed file matches
push: [lint]               # what its git hook runs; preship runs every check, not only these
limits: {file_lines: 500}  # the loc_limit
```

A command declared in both places: `.repokit.yml` wins; propose deleting the copy, because two
lists drift apart. The keys of the block that it replaces: `lint`, `build`, `test`, `typecheck`,
`checks`, `required_proofs`, `loc_limit`.

## `## preship config`: the rest

The repo's `CLAUDE.md` holds a `## preship config` block (legacy heading `## ship config` is
read the same way). One schema, so every repo writes it the same way:

```yaml
# preship config
lint: npm run lint
build: NEXT_BUILD_DIR=.next-ci npm run build   # isolated variants welcome
test: npm run test                              # omit if none
merge_policy: auto                              # auto | ask (default ask)
checks:                                         # extra cheap gates, run after typecheck
  - flowkit docs-health
required_proofs:
  - when: "convex/mcp*"                         # glob over touched files
    run: node scripts/mcp-smoke.mjs             # must exit 0 before merge
loc_limit: 500
simplify: 500   # run /simplify only if changed LOC > N (off = only on request)
reviewer: <github-handle>                       # team repos only
release_prefix: "STAGING RELEASE:|PROD RELEASE:" # only where applicable
branch_cleanup: delete                          # delete | keep | ask
deploy_check: curl -fsS https://app.example/version   # optional shell command: what runs
hooks_skip:                                     # conscious git-hook gaps, flowkit only: its
  pre-push: "CI runs the same lint on every push"  # hooks --verify reports ok-skipped
```

## Keys

- `lint` / `build` / `test` / `typecheck`: no safe default (SKILL.md, Config). Respect
  overrides like isolated build dirs (e.g. `NEXT_BUILD_DIR=.next-ci npm run build`; a normal
  build there kills the user's running dev server).
- `merge_policy: auto | ask`, default **ask**. `auto` = merge immediately once ALL gates and
  required proofs pass (the standing instruction in some solo repos: "no dejes los prs
  abiertos"). `ask` = draft, show exactly what will run, explicit OK, execute.
  **Scope honesty**: merge_policy binds ONLY preship when invoked; nothing stops a web merge
  or `gh pr merge` outside it. It is the reminder, not the lock. The lock is server-side
  branch protection (Settings, Branches, require PR + approval); recommend it once per
  supervised repo. Enforcement scale in one line:
  memory < tool-read config < server-side protection < compiler invariant.
- `checks`: a list of extra commands, each must exit 0 (docs-health, an env drift script, a
  task-key check). `flowkit gate` runs them after lint and typecheck, CI included.
- `required_proofs`: per-repo/per-area field tests that must pass BEFORE merge regardless of
  policy (e.g. "convex/mcp* touched: run scripts/mcp-smoke.mjs, exit 0"). Heavier flows declare
  heavier proofs; a green build is not proof that the feature works. `flowkit gate --full` (or
  `--proofs`) runs each one whose `when` glob matches a file changed on the branch or in the
  working tree; a proof without `when` always runs.
- `loc_limit` (default 500) · `loc_exempt` (files the owner keeps long, one per line: `- <glob> (until YYYY-MM-DD): <reason>`; its `*` also goes into folders) · `simplify` (default 500; `0` = every PR; `off` = only on request) ·
  `reviewer` (team repos) · `release_prefix` rules ·
  `branch_cleanup: delete | keep | ask` (default ask) · `deploy_check` (optional; Step 6 and
  deploy-doctor read it).
- `hooks_skip`: nested map of git hooks this repo consciously does not run, with the reason
  (`flowkit hooks --verify` reports them as ok-skipped instead of failing forever). The
  one-line `hooks_skip: pre-push: "reason"` form is also accepted.

## Typecheck traps (false greens)

The classic trap: `npx tsc --noEmit` against a root `tsconfig.json` that is a
project-references stub (`"files": []` + `"references"`) checks NOTHING and exits 0; the real
command is `tsc --noEmit -p tsconfig.app.json`. Worse, `tsc -b` and the framework build only
cover *referenced* projects; a sibling dir with its own tsconfig that the root doesn't
reference (`convex/`, `functions/`, `workers/`) is checked by none of them, so the repo ships
green with that code broken (it surfaces only at deploy). Chain a `-p` per unreferenced
sibling: `tsc -b --noEmit && tsc --noEmit -p convex/tsconfig.json`.
