# Workspace roots

A workspace root is a git repo that only indexes independent repos cloned inside it. Code is
committed in each sub-repo; the root tracks its index and nothing else. flowkit checks that
contract with `flowkit workspace-health` and sets it up with `flowkit workspace init`.

## Start one

```bash
flowkit workspace init <name> [dir]   # dir defaults to .
```

It runs `git init` when the folder is not a repo yet, and refuses a folder inside another repo
or one wired to the central hooks. Then it writes, from `scripts/templates/workspace/`, each of
these that is missing (a file that exists is kept and named in the output):

| File | Role |
|------|------|
| `.gitignore` | `*`, then the index files allowlisted: work never lands here by accident |
| `.workspace-allowed` | the only paths the root may track |
| `repos.txt` | one sub-repo per line; folders already cloned here are listed from their origin |
| `lefthook.yml` | the `lock-root` pre-commit job |
| `Makefile`, `setup.sh` | its setup target clones what `repos.txt` lists and is missing; its check target runs workspace-health |
| `README.md`, `CLAUDE.md` | the map people and agents read |

Last it installs the lock (`flowkit hooks --lock-root`: the local pin and stubs only, never the
central hooks) and proves it with the hook git runs, each probe in a temp index:

- a commit without `WORKSPACE_INDEX=1` is rejected;
- a path outside `.workspace-allowed` is rejected even with `WORKSPACE_INDEX=1`;
- `WORKSPACE_INDEX=1` commits `.workspace-allowed` (only while it has a change to stage: once
  the index is committed as is, the output says the probe did not run).

A rejection counts only when the `lock-root` job is what failed. The probe file and temp index
are swept before and after the run and on Ctrl-C, as `flowkit hooks --verify` does.

Exit 1 when any probe fails. Then list the sub-repos, run the workspace Makefile's setup target, and commit the index with
`git add -A && WORKSPACE_INDEX=1 git commit -m "workspace index"`.

## The lock

`WORKSPACE_INDEX=1` is an env var, not `--no-verify`: agents may not bypass hooks, and this
way the job still runs and decides. The generated job also rejects staged paths outside
`.workspace-allowed`. `flowkit hooks` at an empty workspace installs only the lock (with no
lock-root job it stops and names `flowkit workspace init`); with clones it wires each sub-repo
and the lock. `flowkit hooks --verify` at a root
checks the lock and then each sub-repo.

## Formats

- `repos.txt`: `<folder> <repo>` per line, `#` starts a comment. `<repo>` is `owner/name` or
  a clone URL (`https://host/owner/name.git`, `git@host:owner/name.git`); both compare as
  `owner/name`, case-insensitive, against the clone's origin. `setup.sh` expands `owner/name`
  with `WORKSPACE_GIT_BASE` (default `https://github.com/`).
- `.workspace-allowed`: one git glob pathspec per line, `#` starts a comment. A plain name
  matches itself and, for a folder, what is under it; `docs/*.md` matches one level (`*`
  stops at `/`), `docs/**` any depth.

## Empty workspace

A root that declares the contract (`.workspace-allowed` or a `lock-root` job), has no clones
yet and is not wired to the central hooks is an empty workspace, not a plain repo (one test,
`ws_root_empty`, for every command): workspace-health checks the allowlist and the
lock and lists what `repos.txt` still has to clone (exit 0 or 1), and `flowkit prompt hooks`
reports it as a workspace instead of asking for `flowkit hooks`.
