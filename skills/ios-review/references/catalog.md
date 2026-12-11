# IOS catalog

Reviewed: 2026-12-11. Refresh by 2027-03-11: rerun the scan on two or three real apps, read
every hit, drop rules whose hits are mostly refuted and add what reviews keep finding by hand.
Swift, SwiftData and App Review rules move every year.

## Contents

- How to read a rule
- Concurrency (IOS-01, 02, 03)
- Data loss (IOS-04, 05, 13)
- Privacy and logs (IOS-06, 07)
- Build reproducibility (IOS-08, 09, 10)
- Platform (IOS-11, 12)
- Not rules on purpose

## How to read a rule

Each id is `IOS-NN-<hash>`: the hash covers the file and what matched, so it survives line
moves. Severity is the default; raise it when the data at risk is the user's (recordings,
notes, photos), lower it when it is a cache that rebuilds itself. A hit is confirmed only after
reading the code around it.

## Concurrency (IOS-01, 02, 03)

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-01 | `@unchecked Sendable` with no comment above or beside it naming what keeps it safe (a lock, a queue, immutability, main-thread confinement) | Read the type: is every mutable field behind that guard? A class with plain `var`s and no lock is a data race | An actor, a `Mutex`/`OSAllocatedUnfairLock`, or make it immutable; at minimum the comment | medium; high when it holds user data |
| IOS-02 | `nonisolated(unsafe)` with no comment naming the guard | Is it written after launch from more than one context? | An actor-isolated property, a lock, or a `let` | medium |
| IOS-03 | `Task.sleep` or `sleep` inside a `while`/`repeat` loop | Is it waiting for state another task will change (polling), or a timer tick? Polling wastes battery and races the event it waits for | `AsyncStream`, a continuation, `withCheckedContinuation`, `requestMediaDataWhenReady`, `AVAssetExportSession.states`, or a `Clock`-driven timer with cancellation | low; medium on a capture or export path |

## Data loss (IOS-04, 05, 13)

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-04 | `try?` on `save()` or a `write…(` call (skipped: `defer` cleanup, caches, temp files, logs) | Is what is written the user's data or a signal another process relies on (a manifest, a completion marker)? | `do/catch` that surfaces the error (state the UI can show, a retry, a log with the error) | high for user data; low for best-effort state |
| IOS-05 | A file that moves or deletes a store (SwiftData `ModelContainer`, Core Data, `.sqlite`, `.store`) and never names `-wal`/`-shm` | Does the quarantine or reset move only the main file? In WAL mode the last writes live in `-wal`; moving the main file alone leaves a store that opens corrupt or loses them | Move or delete the `-wal` and `-shm` siblings with the main file, in that order, and test it | high |
| IOS-13 | `(try? decoder.decode(...)) ?? []` (or `[:]`, `""`, `nil`) | Is the decoded value later written back? A decode failure then turns into an empty list that the next save writes over the user's file | Fail loudly: keep the bad file aside, show recovery, never save an empty fallback over it | high when saved back |

## Privacy and logs (IOS-06, 07)

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-06 | `print`, `debugPrint`, `NSLog` or `dump` outside `#if DEBUG` in app code (tests, scripts, `main.swift` and `Package.swift` skipped) | What does it print? Tokens, keys, URLs with codes, user text or errors with user data reach the device console in Release | `Logger` with `privacy: .private` for anything user or secret, `#if DEBUG` for the rest | high when it prints secrets or user data; low otherwise |
| IOS-07 | An app with no `PrivacyInfo.xcprivacy`, or a required-reason API family (UserDefaults, file timestamps, system boot time, disk space, active keyboards) used in app code and not declared in any manifest | Is the API in the app target (not a test or a tool)? A macOS app outside the App Store may not need a manifest: say so | Declare the category with the matching reason code in the target's manifest; an extension needs its own | high before a submission |

## Build reproducibility (IOS-08, 09, 10)

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-08 | Remote packages (`Package.swift`, `project.yml`, `.xcodeproj`) with no tracked `Package.resolved` | Is the `.xcodeproj` generated and ignored? Then each machine resolves its own versions | Commit `Package.resolved` (for XcodeGen, the one under the generated project's `xcshareddata/swiftpm`, or a workspace that tracks it) | medium |
| IOS-09 | A dependency pinned to a branch | A branch moves under the build; two builds of one commit differ | A version or a revision | medium |
| IOS-10 | A Makefile, script or workflow that picks a simulator by name or by the first `simctl list` match, without `id=` or `OS=` (one hit per file) | Do CI and the owner's Mac pick different devices? Do two runners share one simulator? | Pin `id=<UDID>` per runner (create it in the job), or `name=…,OS=…` | low; medium when CI is flaky |

## Platform (IOS-11, 12)

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-11 | A `UIBackgroundModes` entry (audio, location, fetch, processing) with no code that uses it | App Review rejects a background mode the app does not use | Remove the mode, or point to the code that needs it | medium |
| IOS-12 | `DateFormatter()`, `NumberFormatter()`, `JSONDecoder()`, `CIContext(`, `UIImage(data:` and similar built inside a SwiftUI `View` type, in `body` or a helper it calls (stored and `static` properties skipped) | Is the helper called from `body`? Then it runs on every render | A `static let` formatter, `Date.FormatStyle`, or decode once per data change and store the result | low; medium in lists |

## Not rules on purpose

- **Unstructured `Task {}`.** Too common to grep with any precision (dozens per app); the
  judgment pass checks cancellation and ownership instead.
- **`try?` on `removeItem`.** Cleanup that may find nothing to remove is the normal case.
- **`.font(.system(size:))`, localization, accessibility labels.** Planned for the next phase
  with their own checks.
