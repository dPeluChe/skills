# Platform sections: iOS and Swift, web and React, Go and Rust, CLIs, visual and video

## Contents

- iOS and Swift
- Web and React
- Go and Rust backends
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
- Tokens and session storage in `localStorage`, cleanup of cached data on sign-out, redirect
  targets from a query string validated, `dangerouslySetInnerHTML` and unescaped CSV export.
- Build and bundle: secrets or private URLs in the client bundle, source maps shipped, lazy
  loading of heavy routes, a generated API type file that has drifted from the backend spec.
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

## Command-line and developer tools

- Subprocesses: a child that outlives the tool or keeps its output open, what a TERM or Ctrl-C
  leaves running, arguments from a repo or a file name that reach a shell.
- What it changes on the machine: every file it writes outside its own folder, whether install
  can run twice, what uninstall leaves behind, a backup that a second run overwrites.
- Undo: follow the instructions it prints for bringing something back, also some time later.
- Self-update: checksum or signature, a download cut halfway, who can publish a release, CI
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
