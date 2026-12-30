# IOS catalog

Reviewed: 2026-12-11. Refresh by 2027-03-11: rerun the scan on two or three real apps, read
every hit, drop rules whose hits are mostly refuted and add what reviews keep finding by hand.
Swift, SwiftData and App Review rules move every year.

## Contents

- How to read a rule
- Concurrency (IOS-01, 02, 03)
- Data loss (IOS-04, 05, 13)
- Privacy and logs (IOS-06, 07)
- Security (IOS-29)
- Build reproducibility (IOS-08, 09, 10, 28)
- Platform (IOS-11, 12)
- Accessibility (IOS-14, 15)
- Localization (IOS-16, 17)
- CI and tests (IOS-18 to 21)
- Blueprint and workspace (IOS-22 to 27, `flowkit ios-compare`)
- Not rules on purpose

## How to read a rule

Each id is `IOS-NN-<hash>`: the hash covers the file and what matched, so it survives line
moves. A finding about the whole app (IOS-07 per API family, IOS-15) shows its first hit, but
its id does not depend on that file: a new file that sorts first keeps the id. Severity is the
default; raise it when the data at risk is the user's (recordings, notes, photos), lower it
when it is a cache that rebuilds itself. A hit is confirmed only after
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
| IOS-04 | `try?` on `save()` or a `write…(` call, or on opening `AVAudioFile(forWriting:` / `FileHandle(forWritingTo:` (also split over two lines; an open bound by `guard let` or `if let` is handled and skipped); skipped too: `defer` cleanup, caches, temp files, logs, resume data | Is what is written the user's data or a signal another process relies on (a manifest, a completion marker)? | `do/catch` that surfaces the error (state the UI can show, a retry, a log with the error) | high for user data; low for best-effort state |
| IOS-05 | A file that moves or deletes a store (SwiftData `ModelContainer`, Core Data, `.sqlite`, `.store`) and never names `-wal`/`-shm` | Does the quarantine or reset move only the main file? In WAL mode the last writes live in `-wal`; moving the main file alone leaves a store that opens corrupt or loses them | Move or delete the `-wal` and `-shm` siblings with the main file, in that order, and test it | high |
| IOS-13 | `(try? decoder.decode(...)) ?? []` (or `[:]`, `""`, `nil`), or a `guard` whose `try?` decode falls to `else { return [] }` (or `Type()`, `[:]`, `""`). A helper that wraps `try? decode` and its callers' `?? []` is judgment: read who calls it | Is the decoded value later written back? A decode failure then turns into an empty list that the next save writes over the user's file | Fail loudly: keep the bad file aside, show recovery, never save an empty fallback over it | high when saved back |

## Privacy and logs (IOS-06, 07)

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-06 | `print`, `debugPrint`, `NSLog` or `dump` outside `#if DEBUG` in app code (tests, scripts, `main.swift` and `Package.swift` skipped) | What does it print? Tokens, keys, URLs with codes, user text or errors with user data reach the device console in Release | `Logger` with `privacy: .private` for anything user or secret, `#if DEBUG` for the rest | high when it prints secrets or user data; low otherwise |
| IOS-07 | An app with no `PrivacyInfo.xcprivacy`, or a required-reason API family (UserDefaults, file timestamps, system boot time, disk space, active keyboards) used in app code and not declared in the app's manifest. Each iOS extension target of `project.yml` or the `.xcodeproj` is held to its own: the API in its files, or in a local package it links whose types it uses (the row names the package) | Is the API in the app target (not a test or a tool)? For a package hit, does the extension call that code? For a binary or remote package, look for the manifest inside it. A macOS app outside the App Store may not need a manifest: say so | Declare the category with the matching reason code in the target's manifest. The app's manifest does not cover an extension: Apple asks for one in the bundle of each executable that uses the API ("Describing use of required reason API"); a package can carry its own | high before a submission |

## Security (IOS-29)

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-29 credential | A write to `UserDefaults` or an `@AppStorage` whose key (or, for a neutral key, the value) ends in a credential name: token, password, secret, API key, passcode; `session` only when the file names an access, refresh or auth token. Reads, removals, flags, counts, device and push tokens and encrypted values skipped | Is it a real secret, or a name (`selectedAPIKey` holding which key is chosen)? `UserDefaults` is a plain file that goes into backups | Keychain (`network.md` § Credentials), and delete the old value after moving it | high |
| IOS-29 transport | `NSAllowsArbitraryLoads` true in an `Info.plist` or `project.yml`. Skipped beside `NSAllowsLocalNetworking`, `…InWebContent` or `…ForMedia` (iOS 10 and later then ignore it) and for per-domain exceptions | Which host needs plain HTTP? | HTTPS, or one `NSExceptionDomains` entry with its reason | high; medium with a written reason |
| IOS-29 double | A type named `Mock…`, `Fake…` or `Stub…` that app code outside `#if DEBUG`, previews and tests builds, one per type and file | How does a Release build reach it: a launch argument, a setting, a fallback? | `#if DEBUG` around the type and its use, or move it to the test target | medium; low behind a launch argument only |

## Build reproducibility (IOS-08, 09, 10, 28)

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-08 | Remote packages (`Package.swift`, `project.yml`, `.xcodeproj`) with no tracked `Package.resolved`; in an app with no project-level resolved, remote packages that arrive through a local package (Xcode resolves at the project, so the local package's own resolved does not pin the app) | Is the `.xcodeproj` generated and ignored? Then each machine resolves its own versions | Commit `Package.resolved` (for XcodeGen, the one under the generated project's `xcshareddata/swiftpm`, or a workspace that tracks it) | medium |
| IOS-09 | A dependency pinned to a branch | A branch moves under the build; two builds of one commit differ | A version or a revision | medium |
| IOS-10 | A Makefile, script or workflow that picks a simulator by name, by the first `simctl list` match, or passes `SIM="iPhone…"` to make, without `id=` or `OS=` (one hit per file: the `name=` line when there is one, with a count of the rest) | Do CI and the owner's Mac pick different devices? Do two runners share one simulator? | Pin `id=<UDID>` per runner (create it in the job), or `name=…,OS=…` | low; medium when CI is flaky |
| IOS-28 | A `Package.resolved` pin whose location or revision is not the `.package(url:, revision:)` or `exact:` its neighbour `Package.swift` asks for | Was the manifest repointed (a fork) without resolving again? The resolved file then misleads whoever reads it | Resolve again and commit both files together | low; medium when the app build reads that resolved |

## Platform (IOS-11, 12)

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-11 | A `UIBackgroundModes` entry (audio, location, fetch, processing) with no code that uses it | App Review rejects a background mode the app does not use | Remove the mode, or point to the code that needs it | medium |
| IOS-12 | `DateFormatter()`, `NumberFormatter()`, `JSONDecoder()`, `CIContext(`, `UIImage(data:` and similar, and files read with `Data(contentsOf:)` or `UIImage(contentsOfFile:)`, in the render path of a SwiftUI `View`: `body`, `init`, a `some View` member, or a helper those call. Stored and `static` properties and closures that run later (`.task`, `.onAppear`, a `Button` action) skipped | How often does it render, and how big is the file? It runs on the main actor on every render | A `static let` formatter or `Date.FormatStyle`. For images, load in `.task(id:)` off the main actor and store the result: `preparingForDisplay()` at full size, a `CGImageSourceCreateThumbnailAtIndex` thumbnail for smaller, in an `NSCache` whose `totalCostLimit` works only if each insert passes its cost | low; medium in lists or for photos and video |

## Accessibility (IOS-14, 15)

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-14 | `Text` with `.font(.system(size: <number>))` on its line or the next, no `relativeTo:` (iOS only; icons, `#if DEBUG` and AppKit files skipped) | Is it user-facing text? A fixed size ignores the user's text size setting; a large display number may be a choice, say so | A text style (`.body`, `.title`), `.system(size:relativeTo:)` or `@ScaledMetric` | low; medium for body text |
| IOS-15 | Animations (`withAnimation`, `.animation(`, `.transition(`, `matchedGeometryEffect`, symbol and phase effects) and nothing in the app reads Reduce Motion (one finding per app) | Are the animations large (slides, zooms, parallax) or a short fade? A fade alone is fine | Read `accessibilityReduceMotion` and swap movement for a fade or no animation | low; medium for full-screen motion |

## Localization (IOS-16, 17)

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-16 | A `.xcstrings` key missing, or not in state `translated`, for a language the catalog already ships (one finding per catalog and language; `shouldTranslate: false` and stale keys skipped) | Is the language shipped, or still in progress? `needs_review` text is live in the app | Translate and mark translated; a check in CI keeps it at zero | medium |
| IOS-17 | `NS…UsageDescription` in `Info.plist`, `project.yml` or the project, an app localized in two or more languages, and no `InfoPlist.xcstrings` or `InfoPlist.strings` | Which language is the prompt written in? Users in the other ones see it untranslated | An `InfoPlist.xcstrings` with every permission string in every shipped language | medium |

## CI and tests (IOS-18 to 21)

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-18 | `xcode-select -s` that cannot fail (`\|\| true`, or inside `if [ -d …Xcode… ]`) in a workflow, Makefile or script | Does the job then print or check the version? Otherwise a runner without that Xcode builds with another one and stays green | Fail when the Xcode is missing, or `xcodebuild -version` checked against the pinned one | medium |
| IOS-19 | The Xcode the project declares (`.xcode-version`, `xcodeVersion:` in `project.yml`) differs from the one a workflow selects (`Xcode_X.Y`, `xcode-version:`) | Is one of them a lane that tests the next Xcode on purpose? | One version, read from one place | medium |
| IOS-20 | `continue-on-error: true` on a step or job that builds or tests, or `xcodebuild`/`swift test`/`make test` followed by `\|\| true` | Is it a temporary lane with an issue that tracks it? | Let it fail; split an experimental lane into its own job that is not required | high when it is the only test job |
| IOS-21 | A local Swift package with code (a type or a function) and no `.testTarget` (a re-export shim is skipped) | Is its logic tested through the app's test target instead? Say which | A test target with the package's own cases | low; medium when it holds the data layer |

## Blueprint and workspace (IOS-22 to 27, `flowkit ios-compare`)

Ids carry `repo:path`. Run it from the repo that keeps the report.

| Rule | What it flags | Confirm | Fix | Default |
|---|---|---|---|---|
| IOS-22 | A template convention (`docs/CONVENTIONS.md`, else `AGENTS.md`, else `CLAUDE.md`) with a known check (unchecked Sendable, force unwrap, strict concurrency, warnings as errors, fixed fonts, translations, permission prompts, privacy manifest, Keychain, App Transport Security, file size, SwiftData in views, conventional commits) that no hook, CI step, Makefile, called script, flowkit base hook or build setting runs | Does a check run somewhere the scan cannot see (branch protection, a remote job)? Name it | A hook or CI step, seen failing once on a planted violation | medium |
| IOS-23 | A tooling unit (a tooling or docs file, a make target, a hook command, a make target CI runs) that two or more apps added and the template lacks (the same document in `docs/` and in `docs/GUIDES/` counts as one, here and in IOS-27) | Is it app-specific (a model export script) or what every app needs? | Upstream it to the template | low; medium for CI, hooks and conventions |
| IOS-24 | The same ios-scan finding (rule and path, app name normalized) open in the template and in apps | Same cause in each copy? | Fix the template first, then each app | the rule's default |
| IOS-25 | Swift files of 15+ code lines identical across apps (app name normalized, comments and blank lines ignored) and not in the template, one finding per folder | Will they keep evolving together? | The template, or a shared package the apps depend on | low |
| IOS-26 | A line-level ios-scan rule open in one app on a file a sibling still mostly shares (half its lines or more) where the sibling has no hit | Is the sibling's version a real fix or a removed feature? | Port the fix | the rule's default |
| IOS-27 | An app missing a make target, hook command, CI make step, or a tooling file another app kept, that the template carries (files no app kept are template-only and skipped) | Dropped on purpose, or lost (a regenerated `lefthook.yml`)? | Restore it, or remove it from the template | medium for hooks and CI; low otherwise |

## Not rules on purpose

- **Unstructured `Task {}`.** Too common to grep with any precision (dozens per app); the
  judgment pass checks cancellation and ownership instead.
- **`try?` on `removeItem`.** Cleanup that may find nothing to remove is the normal case.
- **`Text(verbatim:)`.** Most uses are numbers, names and debug screens; a user-facing sentence
  in it is a judgment row (`judgment.md` § Localization).
- **Missing accessibility labels.** An icon button with no label needs the view tree; judged by
  hand or with the Accessibility Inspector on the Mac.
- **A mock declared outside `#if DEBUG` that no app code builds.** A library's public test support
  looks the same; dead code in Release is not a risk to the user.
- **A credential in a file or a saved struct, retries, token refresh.** They need the whole request
  path; judged with `network.md`.
- **`sleep` in tests.** Unit tests wait on async work in many legitimate ways; flaky waits are a
  judgment row (`judgment.md` § Tests).
