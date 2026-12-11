# Judgment pass

What a grep cannot see. Read the code paths that write user data first (save, record, import,
delete, sync), then the ones that run in the background. Each finding takes a `J-<slug>` id
that names the risk, not the file (`J-stale-save-after-await`), so a rerun can match it.

## Contents

- Reentrancy across await
- State ownership
- Cancellation
- When a write fails
- SwiftData and migrations
- Background and lifecycle
- Tests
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
- `@Observable` models read whole in `body` re-render every view on any change; a list that
  reads the whole model is a candidate for narrower properties (measure before claiming).

## Cancellation

- A stored `Task` that is never cancelled outlives its screen. A `Task {}` started in
  `onAppear` instead of `.task` keeps running after the view goes.
- Loops and long work check `Task.isCancelled` or call `try Task.checkCancellation()`.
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
  finished? Interruption (a call, Siri) handled?
- A janitor or cleanup job that deletes files: can it delete one still being written or not
  yet imported?

## Tests

- Each data-loss risk above has a test that fails without its fix: interleaved calls, a corrupt
  file, a failed write, a restart, a migration from the previous schema.
- Modules with no tests at all are a row (one line, not per file).
- UI tests that sleep for fixed times instead of waiting for an element are flaky by design.

## Privacy and product

- Permission strings (`NS…UsageDescription`) say what the app does with the data, in the
  user's languages.
- User files under `Application Support` or `Documents` with the right file protection;
  caches and downloaded models in `Caches`, excluded from backup, rebuildable.
- Anything sent off the device is named in the privacy manifest and the product's privacy
  text.

## Needs a device

Name these as `D-` rows under Not tested, with the command or the manual step:

- Background audio or location surviving a lock, a call and a low-memory kill.
- Performance and memory (Instruments: Time Profiler, Allocations, SwiftUI).
- Camera, microphone, photo library and notification permission flows on a fresh install.
- An install over the previous version with real data (migration on a real store).
