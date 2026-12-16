# Tool harvest: building a tool the next agent can find and extend

Loaded in build mode, and in report mode to decide where a proposed tool goes and how it runs.

## Contents

- Step 1: look for what exists
- Step 2: the tools folder
- Step 3: a file or a folder
- Step 4: how it runs, by stack
- Step 5: the interface
- Step 6: document it in four places
- Done when

## Step 1: look for what exists

Before writing anything, search the repo for a tool that does almost the same job: the tools
folder and its README, `scripts/`, `bin/`, the `Makefile` or `justfile`, `package.json` scripts,
`pyproject.toml` entry points, and the repo's own CLI (`--help`). Grep for the job's nouns (the
file it reads, the table it queries, the endpoint it calls). A match is extended (a flag, an
argument, a subcommand); a second tool that overlaps one that exists is the wrong move.

## Step 2: the tools folder

Tools live in their own folder at the repo root, `tools/`, with its own `README.md`. A repo that
already keeps its agent tools in another root folder with a README (`scripts/`, `bin/`) keeps
using it: one tools folder, never two. Never a temp folder or the scratchpad: that is where the
rewriting came from.

## Step 3: a file or a folder

| The tool needs | Shape |
|---|---|
| one script, its arguments and `--help` | a file: `tools/<name>.<ext>` |
| more than one file (helpers, fixtures, queries, a config, its own tests) or more detail than a README line | a folder: `tools/<name>/` with the entry file and its own `README.md` |

Start as a file; move it to a folder when it grows past that, and update the README line.

## Step 4: how it runs, by stack

Follow how the repo already runs things; never add a runner the repo does not use.

| The repo runs things with | Entry point |
|---|---|
| `package.json` scripts (Node, no Make) | `"<name>": "node tools/<name>.mjs"` in `scripts`, called with `npm run <name> -- <args>` (or the repo's pnpm, yarn or bun) |
| a `Makefile` or `justfile` | a target that calls the file in `tools/`, args as variables (`make <name> CASE=x`) |
| Python (`pyproject.toml`, `uv`, `poetry`) | `python3 tools/<name>.py <args>`, or a `[project.scripts]` entry when the repo already has them |
| its own CLI | a subcommand or a flag of it, with the code in the CLI's tree |
| none of these | the file runs on its own (shebang, executable bit), called by path |

Write it in the repo's own language, stdlib first. A new dependency needs the user's OK.

## Step 5: the interface

- Inputs are arguments (a file, an id, a date, a case name), never paths or values hardcoded from
  the session that inspired it.
- `--help`, or a header line, says what it does and how to call it.
- Read-only unless the job writes; a tool that writes says what and where.
- Exit 0 on success, 1 on a finding or a failure the caller must see, 2 when it could not run.
- No secrets in the file: credentials come from the environment the repo already uses.

## Step 6: document it in four places

| Where | What |
|---|---|
| `tools/README.md` | one line per tool (what it does, how to call it) and a `## Not tools` section listing each one-off with its reason |
| `tools/<name>/README.md` | only for a folder tool: inputs, outputs, examples, limits |
| `README.md` of the repo | one line in its tools or development section pointing to `tools/README.md` |
| `AGENTS.md` and `CLAUDE.md` | one line each: "Reusable tools live in `tools/` (see `tools/README.md`); extend one before writing a new script." No code blocks there: `flowkit docs-health` fails them |

When CLAUDE.md only imports AGENTS.md, the line goes in AGENTS.md alone. The scan reads
`tools/**/README.md` to mark rows covered, so a tool missing from the README keeps showing as todo.

## Done when

- The tool ran once on a real input of the job it replaces, and printed what the inline version
  printed.
- `flowkit docs-health` exits 0.
- The report lists each picked row as built (where, how to call it) or skipped (why).
