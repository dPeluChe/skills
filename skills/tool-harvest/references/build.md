# Tool harvest: building a tool the next agent can find and extend

Loaded in build mode, and in report mode to decide where a proposed tool goes.

## Where it goes

Use what the repo already has, in this order:

| The repo has | The tool becomes |
|---|---|
| its own CLI (a `bin/` entry with subcommands) | a subcommand or a flag of it |
| a `Makefile` or `justfile` | a target that calls a script in the tools folder |
| `package.json` scripts | a script entry that calls a file in the tools folder |
| a tools folder (`scripts/`, `tools/`) | a file there |
| none of these | `scripts/<name>` plus `scripts/README.md` |

Never a temp folder or the scratchpad: that is where the rewriting came from.

## Interface

- Inputs are arguments (a file, an id, a date, a case name), never paths or values hardcoded from
  the session that inspired it.
- `--help`, or a header line, says what it does and how to call it.
- Read-only unless the job writes; a tool that writes says what and where.
- Exit 0 on success, 1 on a finding or a failure the caller must see, 2 when it could not run.
- The repo's own language and stdlib first; a new dependency needs the user's OK.
- No secrets in the file: credentials come from the environment the repo already uses.

## The README

Each tools folder has a `README.md` with one line per tool (what it does, how to call it) and a
`## Not tools` section for the one-offs, each with its reason. The scan reads these files to mark
rows covered. CLAUDE.md and AGENTS.md only point to the README, with no code blocks
(`flowkit docs-health` fails them).

## Done when

- The tool ran once on a real input of the job it replaces, and printed what the inline version
  printed.
- `flowkit docs-health` exits 0.
- The report lists each picked row as built (where) or skipped (why).
