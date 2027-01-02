# Platform sections: what to look for in each kind of repo

## Contents

- iOS and Swift
- Web and React
- Go and Rust backends
- Published library or SDK
- MCP servers
- Convex backends
- Content loaders
- Command-line and developer tools
- Visual and video work

Add the section that matches each repo in the inventory. A repo on a platform with no section
here gets the general checklist and a line in the report saying the platform was reviewed
without a platform list.

## iOS and Swift

Hand the Swift code to `ios-review` when installed (it runs `flowkit ios-scan`, and
`flowkit ios-compare` for a template and the apps cloned from it, or sibling apps). Not
installed: grep by hand and say the ids are not stable.

By hand, in priority order:

- Data loss: `try?` on a write, a decode failure turned into an empty list that the next save
  persists, a store moved aside without its `-wal` and `-shm` files, a stale copy saved across
  an `await`, state edited by two tasks with no serialization.
- Swift 6 concurrency: `@unchecked Sendable`, polling loops with `sleep`, work on the main actor
  that blocks the UI, cancellation ignored.
- Lifecycle: what happens on `.inactive` and `.background` while recording or saving; orphaned
  files recovered on launch; a model or buffer released on a memory warning.
- Privacy manifest for the app and for each extension, credentials kept in `UserDefaults`
  instead of the keychain, permission strings, `Package.resolved` committed.
- Accessibility and localization: Dynamic Type, Reduce Motion, untranslated strings.
- CI: a simulator chosen by UDID, a release build, a job that can actually fail.

**On a Linux box with no Xcode, apps and Apple-framework targets cannot be compiled or
tested**, but do not assume that of everything: a pure Swift package (no `SwiftData`,
`AVFAudio`, `CoreML`, UIKit or SwiftUI) can build and test on Linux when a toolchain exists, so
run what can run. Do not run a build only to watch it fail. Reuse macOS CI results as read
evidence (run id, SHA, status). The report's "Not tested" list names exactly each Swift target
that could not be compiled or tested, each flow that needs a device (background recording, suspension, a model under memory pressure), and the command for
the Mac (`make test`, or `xcodebuild test -scheme <S> -destination 'platform=iOS
Simulator,id=<UDID>'`). A finding read in source is marked "read", never "reproduced".

## Web and React

Hand screens to `ui-review` (rendered pass at phone and desktop widths) and routes to
`screen-map` when installed. By hand:

- Rendering: components that re-render on every keystroke or parent update, inline object and
  function props to memoized children, state lifted higher than needed, derived data kept in
  state, effects with wrong or missing dependencies, lists without stable keys, large lists
  without virtualization, work done in render.
- Data fetching: no request cancellation on fast filter changes, no shared cache key
  discipline, retry logic that contradicts its own comment, errors dropped before the UI.
- Session races: a hook that writes state or cache after an `await` without checking that the
  session or the owner is still the same one; a submit with no guard against a second click.
- Tokens and session storage in `localStorage`, cleanup of cached data on sign-out, redirect
  targets from a query string validated, unescaped CSV export, and every place where text becomes
  markup (`dangerouslySetInnerHTML`, markdown): `checklist.md`, Text that becomes markup.
- Build and bundle: secrets or private URLs in the client bundle, source maps shipped, lazy
  loading of heavy routes, a generated API type file that has drifted from the backend spec.
- Under a strict CSP, an inline script needs a nonce or a hash, and an inline handler (`onclick=`) is
  blocked even with a nonce: it moves to `addEventListener`. Say which ones are there.
- Accessibility and states: empty, loading, error and overflow states exist for each screen,
  focus order and labels, contrast.
- Import-time side effects: setup that runs when a module loads can run before the code that
  configures it, so check the order for instrumentation and global clients.

## Go and Rust backends

- Error paths: `unwrap` and `expect` on request-handling paths, `panic` in handlers, errors
  logged and then ignored, `_ =` on a returned error, goroutines or tasks with no cancellation
  or a leaked channel.
- Time and numbers: signed arithmetic on timestamps and sizes (overflow, `abs` on a minimum
  value), unchecked casts, replay windows missing on signed webhooks.
- Database: transactions around multi-step writes, `ON CONFLICT` clauses that silently drop
  data, pool sizing, queries inside loops, migrations in order with the journal.
- Auth middleware ordering: the guard runs before the handler on every route, including newly
  added ones; per-route scopes; rate limits on secret-guessing paths.
- Outbound calls: SSRF protection on user-supplied URLs, an HTTP client that honors proxy
  environment variables when it should not, timeouts and body size caps.
- Build and release: `cargo clippy -D warnings` or `go vet` and `golangci-lint` in CI, `cargo audit`
  or `govulncheck`, pinned toolchain, base image pinned by digest, and a stop timeout that
  matches how the process handles termination.
- Cancellation in async Rust: a future that is dropped stops at its `.await`. `tokio::time::timeout`
  and `select!` drop it, and so do some servers when the client leaves (check the framework and
  its version). Work after a commit (an event, a cache update) is then lost: run it in a
  spawned task or an outbox.
- Body limits on each router, anonymous routes first. User text inside `LIKE` or `ILIKE` with `%`
  and `_` escaped.
- Durability: after writing a temp file and renaming it, sync the file before and the folder
  after, or a power cut can lose both.
- SQLite with one connection: a query with no index blocks every other one. Read the plan
  (`EXPLAIN QUERY PLAN`) of those on hot paths.
- Installers by `curl | sh`: `curl -fsSL --proto '=https' --proto-redir '=https'` with a time and a
  size limit, and the script wrapped in a function so a cut download runs nothing.
- Toolchain: compare `rust-version`, `rust-toolchain.toml` and what the dependencies need with
  `rustc --version`. A compiler older than those makes the build "not assessed", not a defect.

## Published library or SDK

- `exports`: order of conditions (`types` first, `default` last), and both formats load from a
  packed tarball (`npm pack`, then import and require it). Two copies of a class, one per
  format, break `instanceof`.
- `files` ships what is needed and nothing private; `sideEffects` is true to the code.
- `engines`, the CI matrix and `@types/node` name the same versions; each `peerDependencies` range
  is tested at both ends.
- Release: provenance on, the tag points at a commit of the default branch, the version matches it.

## MCP servers

- Annotations match what each tool does: `readOnlyHint`, `destructiveHint`, `openWorldHint`. A client
  may skip its confirmation because of them.
- Text from outside (pages, issues, messages) comes back delimited, cut to a size and labeled as
  data. It matters most when the same token can write or delete.
- Every tool checks identity and scope on its own. Tokens are not printed by a setup command, nor
  left in a shell history or a config example.

## Convex backends

- `.collect()` on a table that grows reaches the read limit: use an index, and `take` or pagination.
- A shared secret as an argument of a public function is the only lock on it, and every caller has to
  hold it: make it an internal function, or check identity. It reaches the logs when the function
  logs it, returns it or puts it in an error.
- **Read only when the deployment is production**, which is often the only one. Look at
  `CONVEX_DEPLOYMENT` and `CONVEX_DEPLOY_KEY` first (`prod:` in front), and never print the key. `npx convex deploy`
  publishes, `npx convex dev` pushes the functions to its deployment and may ask to make one, `npx convex run` runs
  a function that can write, and `npx convex import` and `env set` change it. None of them runs, and an e2e
  suite that writes there is "not run (production)".
- **Every public function, one by one.** `grep -rnE '= (query|mutation|action|httpAction)\(' convex`, without
  `_generated`, plus the wrappers of the project (`authedMutation`): anybody with the URL can call them.
  List for each one: does it ask who calls (`ctx.auth`, or the helper of the project), which role, and
  **whether the row belongs to the caller**. A role is not enough: a mutation for staff that takes an
  `id` must compare the owner of that row with the user of the session. Compare it with its
  sisters, since the one that forgot is next to three that do it. No check at all is a finding
  unless the data is public on purpose.
- Also in those files: `Math.random` for a draw, a code or an invitation (use `crypto.getRandomValues` in an
  action), a role given by a constant such as one email address, and functions for tests or seeds that
  travel to production, `internal*` ones too.
- Files in `_storage` have a row that says who owns them, a quota per tenant, and go when it does.

## Content loaders

- Incremental: a digest, an `ETag` or an "updated since" decides what changes, and a failed or empty
  answer keeps what was there instead of clearing the store.
- An invalid item fails the build or is reported by name; it does not vanish in silence.

## Command-line and developer tools

- Subprocesses: a child that outlives the tool or keeps its output open, what a TERM or Ctrl-C
  leaves running, arguments from a repo or a file name that reach a shell.
- What it changes on the machine: every file it writes outside its own folder, whether install
  can run twice, what uninstall leaves behind, a backup that a second run overwrites.
- Undo: follow the instructions it prints for bringing something back, also some time later.
- Self-update: checksum or signature tied to the platform and the version asked for (a valid
  signature on an older or another platform's file is not enough), a download cut halfway, who can publish a release, CI
  actions pinned to a commit.
- Text from an unread repo that reaches a terminal, a config or the context of an agent.
- Exit codes and output: a failure that exits 0, a check that passes because it read no file.
- False alarms: run it on real history of real repos. A check that blocks normal work gets
  turned off, and that costs more than what it catches.

## Visual and video work

Code reading alone cannot judge a render. Verify with screenshots or stills:

- Render a representative frame or screen at each target size and save the images under the
  reviewer's own folder; cite the image path and the command that produced it. A visual claim
  with no still is "not verified".
- For video or animation pipelines: render a short clip or a set of stills at the first, middle
  and last frames, check aspect ratio, safe margins, text legibility, audio and caption sync,
  and run the same scene twice to check it is deterministic.
- Look at asset generation and validation: how an asset is created, checked and cached, what
  happens when a generator fails, how many scenes can be produced before a bottleneck (disk,
  memory, one sequential step).
- Style consistency: tokens or a style system versus per-scene hard-coded values, so many outputs
  do not look repetitive or drift. Design and art-direction changes are suggestions for the
  owner, with a still showing the problem, not something to redo.
- Licenses of fonts, music, voices and models used in outputs; generator terms of use.
- `ui-review` and `design-guide` apply when the output is a web UI; `humanize` for generated copy.
