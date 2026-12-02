# Rule catalog

## Contents

- Size and shape: CS-01 to CS-05
- The bar: CS-06, CS-07
- Runtime hygiene: CS-08 to CS-13
- Local environment: CS-14 to CS-16 (detail in `ports-docker.md`)
- Routed elsewhere: CS-17, CS-18

Ids are stable: other skills, waivers and tasks cite them. A rule that changes meaning gets a
new id; the old one is retired, not reused.

Each rule: what it says, how to check it, what is NOT a finding.

## Size and shape

**CS-01 File size.** A source file stays within `loc_limit` code lines (default 500; 400 to 500
is the target). Comments and blank lines do not count.
Check: `flowkit loc-health`; fallback: `wc -l` minus comment and blank lines.
Not a finding: lockfiles, generated code, fixtures and snapshots, data files, migrations.
Fix: split by responsibility. A file of the current work is split in this cycle; a legacy file
barely touched becomes a task.

**CS-02 Comments explain why.** A comment says WHY in at most ~3 lines; HOW belongs to the code
and long explanations to `docs/` with a one-line pointer. A file whose comments rival its code
gets trimmed too.
Check: the comment-heavy list from `flowkit loc-health`; read for narration ("first we loop
over...", "this function returns..."), commented-out code, banner blocks, changelog-in-comments.
Not a finding: license headers, doc comments a public API publishes (JSDoc on an exported SDK,
rustdoc), directives (`// @ts-expect-error -- why`, `# noqa: E501 -- why`).

**CS-03 Code in English.** File names, identifiers and comments are English, whatever language
the team speaks. UI copy and user-facing content follow the product's language.
Check: grep identifiers and file names for non-English words and non-ASCII letters; read
comments in the scope.
Not a finding: domain terms with no good English name (`rfc`, `cfdi`, `curp`), established
names in a schema the code does not own, string literals shown to users.

**CS-04 Reuse on the third copy.** The second copy is tolerated; the third is extracted into a
shared function, hook or component. Applies to hooks and data access as much as to UI.
Check: `jscpd` (15+ duplicated lines) when available; otherwise look for the same hook,
fetcher or component shape in three places.
Not a finding: test setup repeated for readability, two copies.

**CS-05 Barrels only at a library root.** An `index.ts` that only re-exports its folder is
allowed at the root of a library or UI kit (its public API), never one per folder.
Check: `index.(ts|js)` files whose every statement is `export ... from`.
Why: per-folder barrels hide import cycles and pull whole folders into bundles.

## The bar

**CS-06 Do not lower the bar.** A change does not make a gate weaker: no new unreasoned
suppression (`eslint-disable`, `@ts-ignore`, `noqa`, `#[allow]`, `shellcheck disable`), no new
`any` in TypeScript, no skipped, focused or deleted tests, no lost assertions, no lowered
coverage or raised `max`/`limit`, no lint rule turned down, no `continue-on-error` or
`--no-verify`.
Check: `flowkit floor-guard` (exit 0 clean, 1 findings, 2 not run). In audit mode, also the
tree as it is: `flowkit lint-health`, `grep -rn "\.skip(\|\.only(" ` in test folders.
Not a finding: a scoped suppression with a reason (`-- why`); an exception in
`.floor-guard-allow` with a date that has not passed.

**CS-07 Tests that still test.** No tests for code that no longer exists, no tests that assert
nothing, no tests skipped for longer than their reason holds.
Check: test files importing deleted modules (the import fails or points at a removed path),
test bodies without an assertion, `.skip` with no linked reason.
Not a finding: smoke tests whose assertion is "does not throw" when that is the point.

## Runtime hygiene

**CS-08 Env vars read in one module.** `process.env` / `os.environ` / `std::env::var` is read in
one config module that validates and exports typed values; the rest imports from it. Every name
read is listed in `.env.example` (names only).
Check: grep env access outside the config module; diff names read vs `.env.example`.

**CS-09 Logs carry ids, not content.** Logs and error reports name ids, counts and states;
never message bodies, tokens, passwords, full payloads or personal data.
Check: grep log calls that interpolate `body`, `payload`, `req.body`, `token`, `password`,
`email`, `phone` or whole objects.

**CS-10 Identity from the auth context.** Who is acting comes from the verified session or
token on the server, never from an argument the client sends (`userId`, `role`, `orgId` in a
request body or a public function's args).
Check: public handlers or functions that take an actor id as an argument and trust it.
Why: it is the bug behind privilege escalation in apps whose backend is reachable with only its
URL.

**CS-11 Migrations are append-only.** A migration that has run anywhere is never edited; a fix
is a new migration.
Check: `git log` on the migrations folder for modifications to files older than the branch.

**CS-12 The typecheck checks files.** The typecheck command covers the source it claims to
(`tsc --listFiles` lists the app's files; `include` matches the real folders). A green
typecheck over zero files is a false green.
Check: run the repo's typecheck with a file-listing flag once, or plant nothing and read the
config's `include`/`exclude` against the tree.

**CS-13 Generated code is not committed.** Generated clients and types (`convex/_generated`,
Prisma client, GraphQL codegen, OpenAPI clients) are gitignored and regenerated in CI and
setup, unless the repo declares otherwise in its CLAUDE.md.
Check: `git ls-files` for generated folders; CI and README run the codegen step.

## Local environment (detail and examples in `ports-docker.md`)

**CS-14 Dev ports from the project's block.** No tool default ports (3000, 3030, 5173, 4321,
4200, 8000, 8080, 5432, 6379, 27017 on the host). Each project owns a block of 100 starting at
7100 (7100, 7200, 7300...) recorded in one registry; its services use ports inside the block.
Check: dev scripts, framework configs, compose `ports:`, `.env.example`.

**CS-15 Docker compose names the project.** Every compose file sets `name: <project>`, labels
its services with the project, and publishes host ports from the project's block.
Check: compose files for `name:` and `labels:`; container names without the project prefix.

**CS-16 Stop by recorded PID.** Scripts that start a process record its PID and stop exactly
that PID; nothing stops by port (`lsof -ti :PORT | xargs kill`) or by pattern (`pkill -f`,
`killall`), because other sessions and other people's work run on the same machine. Containers
stop with `docker compose stop` for this project only, never `down -v`.
Check: Makefile and scripts for `lsof ... kill`, `pkill`, `killall`, `fuser -k`.

## Routed elsewhere (report in "Routed", do not fix here)

**CS-17 Root docs.** CHANGELOG at the repo root; root and public docs in English; inside
`docs/` the language follows the audience. -> doctos.

**CS-18 Task archives.** `docs/TASK_COMPLETED/YYMM.md` so files sort by date. -> pm-tasks.
