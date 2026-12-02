# Drift tests: a doc claim that fails when the code moves

Rewriting a stale sentence fixes it once. When the claim is mechanical (a command, a hook, an
env var, a version, a file list, a route), a small test that reads the doc and compares it to
the code keeps it true. Propose one per checkable claim found stale; write it only when the
user picks it.

## Shape every drift test keeps

- **The incident on top**, in the repo's language: what the doc said, what was true, who got
  hurt. It is the reason the test exists; without it the next person deletes it.
- **Parse a named section**, and fail loudly when the section is not found (renamed heading,
  moved file). A test that silently parses nothing passes forever.
- **Set equality, both directions** where the doc is a list: the doc names nothing the code
  lacks, and the code has nothing the doc omits. Say which direction failed.
- **The failure message names the fix**: "AGENTS.md says the pre-commit runs `build`; the hook
  does not run it. Fix the doc or the hook."
- **Exemptions are a named set with a reason**, never a regex that swallows everything.

## The six templates

| Claim in the doc | Compare against | Field case |
|---|---|---|
| "the pre-commit runs lint, typecheck, build" | the commands in the hook config | a README promised a stronger gate than lefthook ran, for three PRs |
| env vars a guide lists | every `process.env.X` / `os.environ` read in the source, and `.env.example` | a var read in code, absent from the example; clones failed at boot |
| a runtime or tool version ("Node 18") | `.nvmrc`, `engines`, the CI matrix | the guide said 18, CI pinned 22, the framework no longer booted on 18 |
| a table of test files or scripts | the files in `tests/` or `scripts/` | a test added with no row; nobody noticed |
| commands a doc or skill teaches (`make <target>`, `cli <sub>`) | the Makefile targets, the CLI's subcommands | `flowkit docs-health` covers `make`; a CLI needs its own list |
| routes or nav entries | the router's route table | a nav link to a page that was deleted |

Write it in the repo's test runner and folder (`src/__tests__/docs-*.test.ts`,
`tests/test_docs_*.py`); a repo with no runner gets a script wired into the preship config's
`checks:` list instead.

## Prove it can see

Before proposing it as done: break the claim on purpose (edit the doc line or drop the file),
run the test, show it red; restore, show it green. A drift test never seen failing is a
comment with extra steps.
