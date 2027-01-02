# Rule catalog

## Contents

- Size and shape: CS-01 to CS-05, CS-19
- The bar: CS-06 to CS-08
- Runtime hygiene: CS-09 to CS-15
- Local environment: CS-16 to CS-18, CS-21, CS-22 (detail in `ports-docker.md`)
- Agent work: CS-20
- Without the tools: the fallback for each command

Docs placement and task archives are doctos and pm-tasks rules; this catalog does not number
them (one source of truth), the report routes them.

Ids are stable: other skills, waivers and tasks cite them. A rule that changes meaning gets a
new id; the old one is retired, not reused.

Each rule: what it says, how to check it, what is NOT a finding.

## Size and shape

**CS-01 File size.** A source file stays within `loc_limit` code lines (default 500; 400 to 500
is the target). Comments and blank lines do not count.
This measures a file. A rule about a change ("PRs under 500 lines") is another measure,
`git diff --numstat <default>...HEAD`, and a repo can have both. The config that a tool enforces
wins over prose; when they disagree about what the number measures, report both readings
and ask the owner, never pick one in silence.
Check: `flowkit loc-health --warn 400` (the files between the two numbers are listed as close to the
limit: a plan for the split, not findings; `loc_warn` in the config block sets it for good).
Not a finding: lockfiles, generated code, fixtures and snapshots, data files (an `openapi.json`,
an icon), migrations. The command skips them and names what it skipped for being generated. Of the
migrations it skips only `.sql` files under a `migrations/` folder: migrations written in code
(`migrations.rs`, `migrate.py`, `V1__init.java`) are counted, and the owner exempts the ones that
stay long. In the config block that holds `loc_limit`, one line per file or glob, with a date and a reason:
`loc_exempt:` then `  - db/migrations.rs (until 2027-12-31): one constant per migration`. The command
lists them as `exempt by decision`, and counts them again once the date has passed.
Fix: split by responsibility. A file of the current work is split in this cycle; a legacy file
barely touched becomes a task.

**CS-02 Comments explain why.** A comment says WHY in at most ~3 lines; HOW belongs to the code
and long explanations to `docs/` with a one-line pointer. A file whose comments rival its code
gets trimmed too.
Check: `flowkit loc-health --comments` (comment-heavy files, and each block over 3 lines with where
it starts: candidates to read, not findings by count); read for narration ("first we loop
over...", "this function returns..."), commented-out code, banner blocks, changelog-in-comments.
Not a finding: license headers, doc comments a public API publishes (JSDoc on an exported SDK,
rustdoc), directives (`// @ts-expect-error -- why`, `# noqa: E501 -- why`).

**CS-03 Code in English.** File names, identifiers and comments are English, whatever language
the team speaks. UI copy and user-facing content follow the product's language.
Check: grep identifiers and file names for non-English words and non-ASCII letters; read
comments in the scope.
Not a finding: domain terms with no good English name (`rfc`, `cfdi`, `curp`), established
names in a schema the code does not own, string literals shown to users.

**CS-04 Reuse before writing.** New code uses what the repo already has: a component, hook,
helper, function, class, trait or query that exists a few folders away is imported or extended
(a prop, a variant, a parameter), not written again. When no shared piece exists, the second
copy is tolerated and the third is extracted. Shared pieces are built to be shared: generic
names, no caller-specific branches.
In practice, by stack:
- UI (TS/JS): one `Button`, one `Modal`, one `useFetch`-style hook per concern; no `PayButton`,
  `ButtonNew` or `Button2` that restyles the kit instead of adding a variant.
- Python: helpers in one module (`utils/money.py`), base classes or mixins for shared behavior,
  one query per data shape; no private `_round_money` per service when a public one exists.
- Rust: shared functions in a module, shared behavior as a trait with impls, not the same `fn`
  pasted per crate or handler.
Check: `jscpd --min-lines 15` when installed (it reads TS, Python, Rust, Go and more); then, for
each new or changed component, function or class, search the repo for its name stem and its
signature (`rg -n "def round_|fn round_|function round|Button"`) and look for near-twins:
same props or arguments, names that differ by `New`, `2`, `V2`, `Old`, `Custom`, `My`.
A name or signature match only makes a candidate. Read both bodies: it is a duplicate when they
do the same job, near-copies included (one differs by a class, a default or an option), and the
row names that job.
Not a finding: test setup repeated for readability; two functions with the same name and
different behavior; a copy inside a package that cannot depend on the other (say why).

**CS-05 Barrels only at a library root.** An `index.ts` that only re-exports its folder is
allowed at the root of a library or UI kit (its public API), never one per folder.
Check: `index.(ts|js)` files whose every statement is `export ... from`.
Why: per-folder barrels hide import cycles and pull whole folders into bundles.

**CS-19 No dead or deprecated code left behind.** Code nothing calls is deleted, not kept
"just in case": unused exports and files, functions and classes with no callers, old and new
versions living side by side (`client.ts` and `client_v2.ts`, `pricing_old.py`). Something
marked deprecated (`@deprecated`, `#[deprecated]`, `warnings.warn(..., DeprecationWarning)`)
either has a removal date and its callers are being moved, or has no callers and goes.
Check: the stack's dead-code tool when installed (`knip` or `ts-prune` for TS, `vulture` for
Python, rustc's `dead_code` warnings and `cargo clippy` for Rust, `deadcode` for Go); then
grep each deprecated marker and each `old|legacy|v1|v2|deprecated|backup` file name for its
callers. `repokit orphans`, when installed, lists more candidates; it is never the verdict.
Then try to prove each candidate IS used, by what a search for callers does not see:
- a name built at run time: `import(path)`, `importlib`, `require` of a joined path, a plugin
  registered in a map or a folder read at start;
- something that runs it: build scripts, git hooks, CI workflows, `package.json`, `Makefile`;
- its history: `git log --oneline -- <file>` says whether it is work in progress or was
  disconnected on purpose.
What this saves goes under "Checked, not findings" with what uses it. Code that only tests or
docs name goes there too, as "possible disconnected feature: only <test> names it", never as
dead code: the user knows whether to connect it or delete it.
Not a finding: a public API of a published library (deprecate first, remove in a major);
entry points the framework calls by convention (routes, pages, migrations, CLI commands);
code behind a flag with a named owner and date.

## The bar

**CS-06 Do not lower the bar.** A change does not make a gate weaker: no new unreasoned
suppression (`eslint-disable`, `@ts-ignore`, `noqa`, `#[allow]`, `shellcheck disable`), no new
`any` in TypeScript, no skipped, focused or deleted tests, no lost assertions, no lowered
coverage or raised `max`/`limit`, no lint rule turned down, no `continue-on-error` or
`--no-verify`.
Check: `flowkit floor-guard` (exit 0 clean, 1 findings, 2 not run), or `lowered-bar` in
`repokit gate --rules`. In audit mode, also the
tree as it is: `flowkit lint-health`, `grep -rn "\.skip(\|\.only(" ` in test folders.
Not a finding: a scoped suppression with a reason (`-- why`); an exception with
a date that has not passed, in `allow:` of `.repokit.yml` or in `.floor-guard-allow`.

**CS-07 Tests that still test.** No tests for code that no longer exists, no tests that assert
nothing, no tests skipped for longer than their reason holds, and no tests the runner never
collects.
Check: test files importing deleted modules (the import fails or points at a removed path);
test bodies without an assertion; skips with no linked reason (`.skip`, `xit`,
`@pytest.mark.skip` without `reason=`, Rust `#[ignore]` without a string); files with test
functions outside the runner's pattern (pytest `test_*.py` / `*_test.py`, vitest/jest
`*.test.*` / `*.spec.*` or the config's `include`); obsolete snapshots (`vitest run` or
`jest --ci` reports them).
Not a finding: smoke tests whose assertion is "does not throw" when that is the point;
fixtures and helpers that hold no test functions.

**CS-08 Errors are not swallowed.** A caught error is handled, rethrown or reported with
context; never dropped, and never turned into a default that reads as "no data". The classic
agent move when a fix "needs" a test to pass.
Check: `catch {}`, `catch (e) {}` or a catch that only logs and continues where the caller
needs the failure; `except: pass`, `except Exception: pass`; Go `_ = err` or `if err != nil {}`;
Rust `let _ = fallible()` and `.ok();` on a Result that matters; `.catch(() => {})`. Also the
catch whose whole body returns a default (`[]`, `{}`, `null`, `undefined`, `false`, `0`, `""`,
`nil`, `None`): `catch { return []; }`, `.catch(() => false)`, `except Exception: return {}`.
The caller cannot tell "there is nothing" from "the read failed", and no scanner names it.
Not a finding: a catch with a comment saying why the failure is safe to ignore (best-effort
cleanup, optional telemetry); a default that is the function's contract (an `exists()` that
answers `false` when the file is not there).

## Runtime hygiene

**CS-09 Env vars read in one module.** `process.env` / `os.environ` / `std::env::var` is read in
one config module that validates and exports typed values; the rest imports from it. Every name
read is listed in `.env.example` (names only).
Check: grep env access outside the config module; diff names read vs `.env.example`.

**CS-10 Logs carry ids, not content.** Logs and error reports name ids, counts and states;
never message bodies, tokens, passwords, full payloads or personal data.
Check: grep log calls that interpolate `body`, `payload`, `req.body`, `token`, `password`,
`email`, `phone` or whole objects.

**CS-11 Identity from the auth context.** Who is acting comes from the verified session or
token on the server, never from an argument the client sends (`userId`, `role`, `orgId` in a
request body or a public function's args).
Check: public handlers or functions that take an actor id as an argument and trust it.
Why: it is the bug behind privilege escalation in apps whose backend is reachable with only its
URL.

**CS-12 Input validated at the boundary.** Data entering from outside (HTTP handlers,
webhooks, server actions, queue messages, public functions) is parsed with a schema (zod,
valibot, pydantic, serde with types) before use; the rest of the code trusts typed values.
Check: handlers that read `req.body`, `request.json()`, `formData` or args and use fields
without a schema parse.
Not a finding: internal calls between modules that already receive typed values.

**CS-13 Migrations are append-only.** A migration that has run anywhere is never edited; a fix
is a new migration.
Check: `git log` on the migrations folder for modifications to files older than the branch.

**CS-14 The typecheck checks files.** The typecheck command covers the source it claims to
(`tsc --listFiles` lists the app's files; `include` matches the real folders). A green
typecheck over zero files is a false green.
Check: run the repo's typecheck with a file-listing flag once, or plant nothing and read the
config's `include`/`exclude` against the tree.

**CS-15 Generated code is not committed.** Generated clients and types (`convex/_generated`,
Prisma client, GraphQL codegen, OpenAPI clients) are gitignored and regenerated in CI and
setup, unless the repo declares otherwise in its CLAUDE.md.
Check: `git ls-files` for generated folders; CI and README run the codegen step.

## Local environment (detail and examples in `ports-docker.md`)

**CS-16 No tool default ports.** A dev server or a published container port is never a tool's
default on the host (3000, 3030, 5173, 4321, 4200, 8000, 8080, 5432, 6379, 27017), and a dev
server with no port set falls back to its default. A port already moved off the default stays
where it is, even outside the block scheme: asking to move it again is churn. New projects, and
ports leaving a default, take a block of 100 from 7100 up (7100, 7200, 7300...) recorded in one
registry.
Check: dev scripts, framework configs, compose `ports:`, `.env.example`.
Not a finding: any non-default port already in use; container-internal ports (`6543:5432`);
libraries and CLIs with no dev server.

**CS-17 Docker compose names the project.** Every compose file sets `name: <project>`, labels
its services with the project, and never publishes a default port on the host.
Check: compose files for `name:` and `labels:`; container names without the project prefix.
Not a finding: a repo without compose; ports already moved off the defaults (see CS-16).

**CS-18 Stop by recorded PID.** Scripts that start a process record its PID and stop exactly
that PID; nothing stops by port (`lsof -ti :PORT | xargs kill`) or by pattern (`pkill -f`,
`killall`), because other sessions and other people's work run on the same machine. Containers
stop with `docker compose stop` for this project only, never `down -v`.
Check: Makefile and scripts for `lsof ... kill`, `pkill`, `killall`, `fuser -k`.
Not a finding: a library or CLI with no long-running process; `docker compose stop` scoped to
this project.

**CS-21 Every resource the project creates names it.** Every Docker container, image, volume
and network the project creates carries the project in its name or tag (`orders-api`,
`orders/api:dev`) and `--label project=<project>`; compose labels services, named volumes and
built images (`build.labels`) and declares every volume by name. Temp dirs, terminal sessions
and test databases a script creates on a shared machine carry the project name too. An unowned
resource outlives its project, and cleaning it up becomes guesswork.
Check: compose files for `labels:` and anonymous volumes (`- /data`); scripts, Makefiles and
CI for `docker run` without `--name` and `--label`, `docker build` without a project tag and
`--label`, `docker volume|network create` without the prefix and `--label`, `mktemp -d`
without a project prefix, `tmux new` or `zellij` sessions without a project name.
Not a finding: no Docker; one-shot `docker run --rm`; build cache; throwaway containers on
ephemeral CI runners; containers a test library creates and removes itself.

**CS-22 Clean only what the project created.** Cleanup removes only the project's own
resources, selected by its name or label; a resource with no known owner is listed and left to
its owner. Never a global prune: it reaches every project's images and volumes on the machine.
The same holds for processes (`npm run dev`, a server, a watcher): a process with no recorded
PID (CS-18) is found by the project's own port, stopped only after its working directory is
confirmed to be this project, with a plain `kill` first and `-9` only for that same PID.
Check: scripts and Makefiles for `docker {system,container,image,volume,network} prune`
without `--filter label=project=<project>`; `docker rm` or `docker rmi` over unfiltered
`$(docker ps -aq)` or `$(docker images -q)`; `rm -rf` of shared temp roots (`/tmp/*`);
`kill -9` of a PID taken from a port or a name without checking whose it is.
Not a finding: a prune filtered by the project's label; `docker builder prune` (build cache has
no owner label); removing the project's own temp dir by its exact path.

## Agent work

**CS-20 Repeated agent work is a tool.** A script, query or call an agent writes in a temp dir
and runs again in a later session (any agent: Claude, Codex, opencode, agy, Devin) becomes a
tool of the repo: a script in its tools folder, a make target, or a subcommand of its own CLI.
Before adding one, the existing tools are read first: a flag, an argument or an overload of one
that does almost the same beats a second tool. Each tools folder has a README.md listing every
tool (what, how to call it); CLAUDE.md and AGENTS.md only point to that README, with no code.
Check: `flowkit prompt tools` (rows marked "todo"); `flowkit docs-health` (code in agent files,
tools folders their README does not list). Building the tools is the tool-harvest skill's job:
the finding routes there.
Not a finding: edits to files (a patch script is how an agent edits, not a tool); a one-off
listed under "Not tools" in the README with its reason; a repeat inside one session only.

## Without the tools

Nothing here installs anything. Say in the report which one ran.

| Command missing | Use instead | If that is not possible |
|---|---|---|
| `flowkit loc-health` | the command below the table, one language at a time | |
| `flowkit lint-health` | read `eslint.config.*` or `biome.json` for rules off outside `overrides`; `rg -n 'eslint-disable\|biome-ignore'` | |
| `flowkit floor-guard`, `repokit gate --rules` | `git diff <default>...HEAD` read for new suppressions, skips, lost assertions, changed limits | |
| `repokit run` | the lint, typecheck and test commands of `package.json`, `Makefile` or CI | not assessed (no repokit) |
| `repokit doctor --lint` | nothing equal: a lint that passes does not show which languages it reads. Compare the extensions in the tree with the ones the lint config names | not assessed (no repokit) |
| `repokit orphans` | CS-19 by hand: each file's name searched in the repo, hidden uses included | not assessed (no repokit) |
| `repokit docs` | `flowkit docs-health` | not assessed (no repokit) |
| `jscpd` (CS-04) | `rg -n` for the name stem and the signature, then read both bodies | |
| `vulture` (CS-19, Python) | `ruff check --select F401,F811,F841` if ruff is installed; for each `def` and `class`, `rg -w <name>` with one result is a candidate. Read decorators, `__all__`, `getattr` and the entry points before saying dead | |
| `knip`, `ts-prune` (CS-19) | `npx --no-install tsc --noEmit --noUnusedLocals --noUnusedParameters` for what a file does not use; `rg -w <export>` for what nobody imports | |

```bash
# code lines per file, comments and blanks out; drop the `#` branch outside shell, Python and YAML
git ls-files '*.ts' '*.tsx' | xargs awk '!/^[[:space:]]*($|\/\/|\/?\*|#)/ {n[FILENAME]++}
  END {for (f in n) if (n[f] > 400) print n[f], f}' | sort -rn
```
