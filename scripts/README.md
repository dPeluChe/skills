# scripts

Entry points of the repo. The modules they load live in `lib/` (map in
[FLOWKIT_INTERNALS](../docs/ARCHITECTURE/FLOWKIT_INTERNALS.md)); the suite's modules in `tests/`.

| Script | What it does | How to call it |
|---|---|---|
| `install.sh` | flowkit's entry point: parses the mode and flags, loads `lib/`, dispatches | through `bin/flowkit` (`flowkit help`) |
| `gate.sh` | the repo's gates as one command, for places git hooks do not run (CI, /ship) | `flowkit gate [--full]` |
| `test-hooks.sh` | runs the suite in `tests/` | `bash scripts/test-hooks.sh` |
| `collect-fixture-logs.sh` | copies the suite's per-fixture logs into one folder for CI upload | CI only (`.github/workflows`) |
