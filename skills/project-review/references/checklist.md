# Project review checklist: the areas, the owner's rules, and who covers each

## Contents

- Who covers what, and the fallback
- Architecture and modularity
- Security
- Reliability and error handling
- Data and migrations
- Performance and renders
- Observability and logs
- Tests and CI
- Workflows and Compose files
- Releases and signing
- Web delivery
- Dependencies and supply chain
- Docs
- The owner's code rules

A project that checks other projects also gets `validators.md`: planted defects, and what got past.

Each area is a prompt to look, not a quota: an area with nothing found is written as "looked,
nothing concrete" with what was read. An area that was skipped is "not assessed (why)".

## Who covers what, and the fallback

When the sibling skill is installed, call it through the `Skill` tool, import its findings as
candidates and verify them like any other. Not installed (or it fails to run): do the area by
hand from the list below, and write "by hand, `<skill>` not installed" in the coverage table.
The sibling's depth is lost in that case; say so rather than implying equal coverage.

| Area | Sibling skill | Fallback by hand |
|---|---|---|
| Swift concurrency, silent saves, privacy manifest | `ios-review` | the iOS list in `platforms.md` |
| Web screens, accessibility, broken states | `ui-review` | the web list in `platforms.md` |
| Screens and how they connect | `screen-map` | trace navigation in code, list orphans and dead ends |
| Landing, search and AI-search hygiene | `seo-review` | title, canonical, robots, sitemap, rendered content |
| Dependencies, secrets in bundles, cost traps | `deps-review` | lockfiles, pins, install scripts, advisories, key exposure |
| File size, reuse, dead code, swallowed errors, env, logs | `coding-standards` | the owner's rules below; `repokit size`, `repokit gate --rules`, `repokit orphans` (without repokit: `flowkit loc-health`) |
| Docs structure and staleness | `doctos` | the Docs list below; `repokit docs` (without repokit: `flowkit docs-health`) |
| Backlog health and stale tasks | `pm-tasks` | read the backlog, check each open item against git |
| Where the project stands | `kickoff` | the inventory and docs-versus-reality steps in `process.md` |
| Security of one diff or PR | the built-in `security-review` | the Security list below |

Where both tools are installed, repokit decides, and the report names the one that ran: they do not
measure the same. `repokit gate` looks at what a branch made worse, `repokit size` and `flowkit
loc-health` at the whole tree. `flowkit docs-health` reads links inside code blocks that `repokit
docs` leaves out, and also looks at where each doc is. Neither installed: the lists below.

Platform detail beyond these rows is in `platforms.md`.

## Architecture and modularity

- Layers and ownership: who may call whom; does the code follow the documented layering?
- Boundaries between app, backend, SDK and infra: one source of truth per contract, generated
  clients regenerated from it.
- Modules that do too much: a file or class that mixes transport, rules and storage.
- Hidden coupling: shared mutable state, global singletons, circular imports, a feature that
  reaches into another's internals.
- Dead or disconnected features: code with no caller, a route no client uses, a flag never set.

## Security

- **Auth and sessions**: every route and every tool or MCP entry point checks identity and
  authorization on the server, not only in the UI; token lifetime, rotation, revocation; scopes
  enforced where the data is read.
- **MFA and recovery**: factors enforced, recovery paths not weaker than the factor, rate limits
  and lockout on every secret-guessing path, reauthentication before sensitive changes.
- **Secrets**: none in the repo or its history, none in client bundles, `.env` handling, logs
  that leak tokens, example files that carry live values. Mask any value you quote.
- **Supply chain**: lockfiles committed, versions pinned, and third-party CI actions pinned to a full
  commit SHA (a tag can move), base images pinned, install scripts, non-registry sources, who may publish.
- **Input validation**: size limits, type checks, injection (SQL, shell, template, path), SSRF on
  any server-side fetch of a user URL, redirect targets, file upload type and name, deserialization.
  A segment of a URL made with `encodeURIComponent` still lets `.` and `..` through, and `new URL()` or `fetch`
  resolves them: `/items/../admin` is another route. The code has to refuse those two values.
- **Text that becomes markup**, wherever the app shows text it did not write (a comment, a
  message, a model's answer, an imported file). List each place: HTML-insertion APIs
  (`innerHTML`, `dangerouslySetInnerHTML`, `v-html`), markdown renderers, hand-written helpers that
  turn `**` into a tag. For each one: where the text comes from, and what escapes or sanitizes it. Then: does
  every view of the same content go through it (the preview, the email, the export, the admin
  screen)? Does it load images or frames by itself, which link schemes does it let through
  (`javascript:`, `data:`), and what would the content security policy stop (Transport and headers,
  below)? Say `read` or `ran`. A test needs a control case: a harmless tag that the sanitizer keeps,
  to prove the input got there.
- **Text made for an agent**: a "copy for agent" button, a generated brief or report. Whoever pastes
  it hands it to an agent with tools, so an error title, a URL, a log line or page content from
  outside is an injection path. Look for the function that builds it: outside text goes in a
  labeled block that says it is data, inside a fence longer than any run of backticks in it, cut
  to a size. Instructions come only from the product's own template.
- **Transport and headers**: no CORS `*` on what needs a session, cookie flags, TLS to the database and
  cache. A server of pages sends `Content-Security-Policy` with `frame-ancestors` (or
  `X-Frame-Options`), `X-Content-Type-Options: nosniff`, `Referrer-Policy` and, on HTTPS, HSTS: look in
  the proxy's config (`nginx.conf`) and in the code, since one can drop what the other sets. Nothing
  that changes state answers to `GET`, `/logout` included.
- **Checks that fail open**: what does each gate return when the field it reads is null, missing or of
  another type, or when the service it asks is down? A check that answers "not blocked" on missing
  data lets everyone in. Look for a test of that case.
- **Example values that work**: an `.env.example` with `change-me` where the service starts and
  accepts it. The start has to refuse it, or the line is commented out.

A security finding's file, line and exploit path stay in the private destination (`issues.md`).

## Reliability and error handling

- Errors swallowed (`catch {}`, `try?`, `_ =`, `.ok()`), a failure turned into an empty value
  that is then saved over good data.
- Timeouts and cancellation on every outbound call; retries with backoff and a cap, only on
  idempotent calls; what happens to the in-flight request when the caller is gone.
- Resource cleanup: sockets, listeners, file handles, timers, subscriptions, temp files.
- Concurrency: races across an `await` or a lock, check-then-write without a transaction,
  background jobs that run twice, queues with no dead-letter path.
- Startup and shutdown: config validated at boot, graceful stop, readiness versus liveness.

## Data and migrations

- Migrations are ordered, reversible or explicitly one-way, and safe on a table with data
  (locks, backfills, default values); the journal and the files agree.
- Constraints live in the database, not only in code: foreign keys, uniqueness, not-null.
- Indexes match the queries the hot paths run; pagination on every list; no unbounded read.
- Backups, retention and deletion: what is kept, for how long, how a user's data is removed.
- Generated schema and API types regenerate without a diff.

## Performance and renders

- Backend: N+1 queries, unbounded result sets, work done per request that could be cached or
  moved to a job, blocking calls on an async path.
- Frontend: needless re-renders (inline objects and functions as props, state held too high,
  missing keys, effects that set state they depend on), derived values recomputed each render,
  large lists without virtualization, heavy work on the main thread, bundle size and lazy loading.
- Mobile: work on the main thread, large images decoded at full size, models and buffers kept
  after a memory warning.
- A performance claim needs a measurement or is marked "not measured".

## Observability and logs

- Structured logs with a request or trace id across services; levels used consistently.
- No secrets, tokens or personal data in logs; debug logging off in release builds.
- Errors reach a place someone looks (alerting, error tracking); health endpoints and metrics
  exist for the critical flows; a failed background job is visible.
- **What the error or analytics SDK sends**, where there is one. Its address (the DSN) is `https` on any
  public host, and the setup refuses `http`. A heartbeat with the key in a header of its own follows no
  redirects: HTTP clients drop `Authorization` on another host, not a custom header. An invalid address
  does the same in every service: all start without telemetry, or none starts. The scrubbing covers the message, the text of the exception,
  the tags and the extra data, and not only the request: a token in an error text goes out with it.

## Tests and CI

- The suite runs and is green on the pinned SHA (ran, not assumed); flaky or skipped tests listed.
- The critical flows have tests that would fail if the flow broke; contracts have a drift check.
- CI runs the same checks the repo documents, on every PR, and can fail (a lint that reaches no
  files, a job with `continue-on-error`, a required check that is not required are findings).
- repokit, runners and telemetry of each repo: the per repo table in `process.md`.
- `repokit gate` and `flowkit floor-guard` show whether recent branches lowered the bar.
- Release and deploy workflows: permissions minimal, secrets scoped, third-party actions pinned; what
  signs or publishes, in Releases and signing.

## Workflows and Compose files

Read each one; no scan covers all of this.

- **GitHub Actions**: a `permissions:` block with the least each job needs; third-party actions at a
  full commit SHA; `pull_request` from forks never on a `self-hosted` runner of a public repo;
  `pull_request_target` never checks out the code of the pull request; event text (a title, a branch
  name) reaches a script through `env:`, not through `${{ }}` inside `run:`.
- **Compose, ports and access**: a database or cache is published on `127.0.0.1:` or not at all
  (`"5432:5432"` listens on every interface), and has a password: no `trust`, no Redis without one
  on a shared network.
- **Compose, secrets**: `${VAR:?missing}` for a secret, so the start fails. `${VAR:-}` starts with an
  empty token.
- **Compose, in production**: a `healthcheck` where another service waits for it, memory and process
  limits, and an image by version or digest, not `:latest`.
- **A container that runs code from others** (a sandbox, a runner, an agent): `--cap-drop=ALL`,
  `--security-opt no-new-privileges`, `--pids-limit`, and `--memory` with the same `--memory-swap`:
  without it, the container can use as much swap again on top of its RAM. `--privileged` and the Docker socket only from a written list. Its network does
  not reach private ranges nor the cloud metadata address, `169.254.169.254`. Each repo has its own
  package cache: a shared one lets one repo write what another installs.

## Releases and signing

For a repo that publishes something others install: an app with an updater, a CLI, a package. Who can
make a release that its users' machines will trust?

- **Where the keys live**: the signing key and the publishing token are secrets of a GitHub Environment,
  with its reviewers and only `main` or protected tags allowed. As a secret of the repo, any
  workflow on any branch reads it, `workflow_dispatch` included: whoever can push a branch can sign.
- **Which tag is released**: the workflow checks the tag's format and that its commit is in the
  main branch (`git merge-base --is-ancestor "$GITHUB_SHA" origin/main`, with enough history
  fetched) before it builds. Without it, a tag on any commit is a release.
- **Building apart from signing**: the key is not in the environment of the step that builds. A
  `build.rs`, a proc macro, an npm script or a bundler plugin runs code of every dependency there, and
  reads it. It enters in a last step, or job, that only signs the finished files.
- **What a person can check by hand**: `SHA256SUMS` beside the files, and installers signed for their
  system (Authenticode, notarization, a signed package). The updater's own signature protects who
  updates, not who downloads it the first time.

Where the finding goes: the first three belong to the repo that holds the workflow. In a repo that only
publishes the binaries, report what its visitors can see (no checksums, an unsigned installer) and say
nothing of the private repo that builds them. A way to sign or publish without permission is a
security finding, by the table in `issues.md`. `read` is enough for the workflow; the environment's
reviewers and the tag rules need the repo's settings (`gh api repos/<owner>/<repo>/environments`), or
are "not assessed".

## Web delivery

What sits between the code and the browser, which no sibling skill owns:

- The proxy's headers (Security, above) and its cache rules: `index.html` is not cached for long,
  files with a hash in the name are.
- The `Dockerfile`: base image by digest, and no `npx <tool>` that downloads at build time.
- **Chunk sizes, when a build is already there**: `find dist -name '*.js' -size +500k`, and what is in
  the big ones. No build there: not assessed, or build it under the rule in `SKILL.md`.

## Dependencies and supply chain

Delegate to `deps-review` where installed. By hand: known advisories on what ships, abandoned or
single-maintainer packages on a critical path, duplicate versions of one package, dev-only
tools in runtime dependencies, license terms that conflict with how the project ships.

A public repo, by hand in both cases: a `LICENSE`, also inside what it publishes (`npm pack --dry-run`); a
`SECURITY.md` with a private way to report; and, when its actions are pinned to a commit, a
`.github/dependabot.yml` or the like that moves them. A pin that nobody moves keeps the old defects.

## Docs

- Root has the standard files; the rest lives in `docs/`: `ARCHITECTURE`, a decisions record
  (why, not only what), guides, `docs/CONVENTIONS.md` with the rules the code is held to.
- README setup commands work from a clean clone; paths and commands the docs name exist.
- `AGENTS.md` and `CLAUDE.md` agree with each other and with the code.
- A decision recorded in the docs is cited when a finding touches it.

## The owner's code rules

Apply them to every repo, and quote the rule in a finding:

- Files stay under 400 to 500 code lines; split by responsibility before a file crosses.
  `repokit size` or `flowkit loc-health` measures it. A broad file split is a large change: schedule it last.
- Reusable components and functions, no duplicated code: search for a second copy before
  accepting a new one; `repokit orphans` and a grep for near-identical blocks.
- Optimized renders with no unnecessary re-renders, checked in the code of each screen.
- Everything goes through pull requests: protected default branch, no direct pushes, no hooks
  bypassed. A repo that allows direct pushes to the default branch is a finding, once its
  rulesets were read (`process.md`, Per repo).
- Comments say why, code is in English, no dead or deprecated code; `coding-standards` owns
  these when installed.
