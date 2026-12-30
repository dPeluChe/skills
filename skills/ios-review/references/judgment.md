# Judgment pass

What a grep cannot see. Read the code paths that write user data first (save, record, import,
delete, sync), then the ones that run in the background. Each finding takes a `J-<slug>` id
that names the risk, not the file (`J-stale-save-after-await`), so a rerun can match it.
Credentials and requests are in `network.md`; camera, audio and models in `media.md`.

## Contents

- Reentrancy across await
- State ownership
- Cancellation
- When a write fails
- SwiftData and migrations
- Background and lifecycle
- Accessibility
- Localization
- Tests
- CI and Makefile
- Privacy and product
- Needs a device

## Reentrancy across await

The race Swift 6 does not catch: an actor or `@MainActor` method reads state, awaits, then
writes back what it read. Another call ran during the `await` and its change is lost.

- Look for read, then `await`, then save of the same model or array. The fix re-reads after
  the `await`, or does the whole update in one synchronous step on the actor.
- Two taps on a button that starts async work: is there a guard (a state flag, a disabled
  button, a stored task that is reused)?

## State ownership

- Who owns each piece of mutable state: one actor, the main actor, or nobody? State owned by
  nobody and touched from tasks is a row.
- State that threads share and cannot await (a capture or audio callback): `Mutex` from iOS 18,
  `OSAllocatedUnfairLock` from iOS 16, in place of `@unchecked Sendable` over a loose lock. A correct
  `NSLock` is a preference, not a row; any lock held across an `await` is a row.
- `@Observable` models read whole in `body` re-render every view on any change; a list that
  reads the whole model is a candidate for narrower properties (measure before claiming).

## Cancellation

- A stored `Task` that is never cancelled outlives its screen. A `Task {}` started in
  `onAppear` instead of `.task` keeps running after the view goes.
- Loops and long work check `Task.isCancelled` or call `try Task.checkCancellation()`.
- Cancelling a `Task` reaches only code that listens. `URLSession`'s async methods and
  `AVAssetExportSession.export(to:as:)` do; a callback API inside a continuation (a `dataTask` with
  a completion, `exportAsynchronously`) goes on until `withTaskCancellationHandler` cancels it.
  That handler can run at once and on another thread: what if the operation does not exist yet?
- A download or model load that can be cancelled leaves no partial file behind.

## When a write fails

For each write path: what does the user see if it throws? Silence, a spinner forever and
an empty list that later saves over the file are rows. A good path keeps the data, says what
failed and offers a retry.

## SwiftData and migrations

- A schema change has a `VersionedSchema` and a migration plan, and a test that opens a store
  written by the previous version.
- Opening a store that fails: quarantine with its `-wal`/`-shm`, recovery screen, no silent
  reset.
- After each save the app does not refetch everything (a full fetch per save grows with the
  data).

## Background and lifecycle

- Recording or exporting when the app goes to background: is the file closed and the segment
  finished? Interruption (a call, Siri) handled? The rest is in `media.md`.
- A janitor or cleanup job that deletes files: can it delete one still being written or not
  yet imported?

## Accessibility

- Icon-only buttons and images that carry meaning have an `accessibilityLabel`; decorative ones
  are hidden (`accessibilityHidden(true)` or `Image(decorative:)`).
- Controls built from `onTapGesture` on a shape instead of a `Button` lose the button trait and
  VoiceOver activation.
- Layouts that hold at the largest accessibility text size: fixed `frame(height:)` around text,
  `lineLimit(1)` on labels that grow. Say "not checked at AX5" unless it was run.
- State carried by color alone (a red dot for error) has a label or a symbol too.

## Localization

- User-facing sentences in `Text(verbatim:)`, string concatenation or `String(format:)` built
  in code skip the catalog; a debug screen behind `#if DEBUG` is fine.
- Plurals use the catalog's plural variations, not `count == 1 ? … : …`.
- Dates, numbers and units go through `FormatStyle`, not fixed patterns like `"dd/MM"`.
- Text that the app sends to a model or a server and shows back states which language it is in.

## Tests

- Each data-loss risk above has a test that fails without its fix: interleaved calls, a corrupt
  file, a failed write, a restart, a migration from the previous schema.
- Look for both kinds before saying there are none: Swift Testing (`@Test`, `#expect`, one test with
  many `arguments:`) and XCTest, which UI tests still need.
- Swift Testing runs tests in parallel in one process: does each SwiftData test build its own
  in-memory container? A `static` one shares rows between tests. `.serialized` orders one suite, not
  the others.
- Modules with no tests at all are a row (one line, not per file); IOS-21 finds the packages.
- Tests that wait with a fixed `sleep` or `Task.sleep` for async work instead of awaiting it, an
  expectation or a polling helper with a deadline, are flaky by design; UI tests wait for an
  element (`waitForExistence`).
- A test that passes when the feature is removed (asserts nothing, or only that no error was
  thrown) is a row.

## CI and Makefile

- The test job runs the same command the owner runs (`make test`), on a simulator created or
  pinned by UDID per runner; two jobs on one self-hosted Mac must not share a simulator.
- Format, lint and string-catalog checks run in CI or a hook, not only on the owner's Mac.
- A failing job blocks the merge (required check); a lane allowed to fail is named as such.
- The Xcode version lives in one place that the Makefile, `project.yml` and the workflow read.

## Privacy and product

- Permission strings (`NS…UsageDescription`) say what the app does with the data, in the
  user's languages.
- User files under `Application Support` or `Documents` with the right file protection;
  caches and downloaded models in `Caches`, excluded from backup, rebuildable.
- A downloaded model is pinned: a fixed revision or commit and a size or hash checked after the
  download, never the moving default branch (a `revision: nil` gets whatever is newest).
- iOS purges `Caches` under storage pressure: the "model present" state is checked again when
  the app returns to `.active`, not only at launch.
- Anything sent off the device is named in the privacy manifest and the product's privacy
  text.

## Needs a device

Name these as `D-` rows under Not tested, with the command or the manual step:

- Background audio or location surviving a lock, a call and a low-memory kill.
- Performance and memory (Instruments: Time Profiler, Allocations, SwiftUI).
- Camera, microphone, photo library and notification permission flows on a fresh install.
- An install over the previous version with real data (migration on a real store).
