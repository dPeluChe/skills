# Tool harvest: building a tool the next agent can find and extend

Loaded in build mode, and in report mode to decide where a proposed tool goes and how it runs.
`<tools>` below is the repo's tools folder (Step 2).

## Step 1: look for what exists

Search `scripts/`, `bin/`, `tools/` and their READMEs, the `Makefile` or `justfile`,
`package.json` scripts, `pyproject.toml` entry points and the repo CLI's `--help`, and grep for
the job's nouns (the file it reads, the table it queries, the endpoint it calls).

## Step 2: the tools folder

`<tools>` is `tools/` at the repo root, with its own `README.md`, unless `scripts/` or `bin/`
already has a README listing tools: then that folder, never a second one. Other folder names are
not read by the scan, so its rows would never turn covered.

## Step 3: a file or a folder

| The tool needs | Shape |
|---|---|
| one script, its arguments and `--help` | a file: `<tools>/<name>.<ext>` |
| more than one file (helpers, queries, a config, its own tests) or more than a README line of detail | a folder: `<tools>/<name>/` with the entry file and its own `README.md` |

Start as a file; move it to a folder when it grows past that, and update the README line.

## Step 4: how it runs, by stack

Follow how the repo already runs things; never add a runner the repo does not use.

| The repo runs things with | Entry point |
|---|---|
| `package.json` scripts (Node, no Make) | `"<name>": "node <tools>/<name>.mjs"`, called with `npm run <name> -- <args>` (or the repo's pnpm, yarn or bun) |
| a `Makefile` or `justfile` | a target that calls the file in `<tools>/`, args as variables (`make <name> CASE=x`) |
| Python (`pyproject.toml`, `uv`, `poetry`) | `python3 <tools>/<name>.py <args>`, or a `[project.scripts]` entry when the repo already has them |
| its own CLI | a subcommand or a flag of it, with the code in the CLI's tree |
| none of these | the file runs on its own (shebang, executable bit), called by path |

Write it in the repo's own language, stdlib first; a new dependency needs the user's OK.

## Step 5: the interface

- Inputs are arguments (a file, an id, a date, a case name), never paths or values hardcoded from
  the session that inspired it; `--help` or a header line says how to call it.
- Exit 0 on success, 1 on a finding or a failure the caller must see, 2 when it could not run.

## Step 6: document it

| Where | What |
|---|---|
| `<tools>/README.md` | per CS-20: one line per tool, plus a `## Not tools` section with each one-off and its reason |
| `<tools>/<name>/README.md` | only for a folder tool: inputs, outputs, examples, limits |
| the repo `README.md` | one line in its tools or development section pointing to `<tools>/README.md` |
| `AGENTS.md` and `CLAUDE.md` | one line: "Reusable tools live in `<tools>/` (see `<tools>/README.md`); extend one before writing a new script." In AGENTS.md alone when CLAUDE.md imports it |

A row turns covered when the last word of its key (a temp script name, a make target, a url
path, a database file such as `app.db`) appears in those files, so name it in the README line.
Rows keyed by a bare client (`psql`, `mysql`, `mongosh`, `redis-cli`) and most inline programs
stay todo until their sessions age out; mark them built in the report.

## Done when

- The tool ran once on a real input of the job it replaces and printed what the inline version
  printed.
- `flowkit docs-health` exits 0 and prints no note for the tools folder.
- The report lists each picked row as built (where, how to call it) or skipped (why).
