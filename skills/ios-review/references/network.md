# Security and networking

For an app that signs in, keeps a token or talks to a server. Follow one request from the tap to
the saved answer, then ask what each failure on the way does.

## Credentials

- Where does each token, password and key live? IOS-29 reads the `UserDefaults` writes whose key
  names a credential; a token inside a saved struct, a file or `Info.plist` is judged here.
- Does the Keychain accessibility match who reads it? `WhenUnlockedThisDeviceOnly` for the
  foreground, `AfterFirstUnlockThisDeviceOnly` when a background task or an extension reads it: the
  stricter one makes a background refresh fail while the phone is locked.
- A `ThisDeviceOnly` item does not reach a new phone: does the app then ask to sign in, or fail?
- Sign-out removes the tokens, the user's offline store, the cached responses and the queued
  writes. Would the next account see or send anything of the previous one?

## Transport

- Each App Transport Security exception names one domain and says why. App Review asks for the
  reason of an app-wide one. `NSAllowsLocalNetworking` for devices at home is fine.

## Requests that fail

- `URLSession` does not throw on a 4xx or 5xx: is the status checked before the body is decoded or
  saved?
- Two requests get a 401 at once: do both refresh the token? A server that rotates refresh tokens
  then signs the user out. One stored refresh task that the others await, with no `await` between
  checking it and storing it.
- A refresh the server rejects ends in sign-in, not in a loop; one that fails with no network keeps
  the session.
- A retry has a limit, a growing delay with jitter, obeys `Retry-After` on a 429 and stops when the
  task is cancelled.
- A write repeated after a timeout may have arrived the first time. An `Idempotency-Key` helps only
  if the server supports it: is there one per user action, saved with the queued write, not one per
  attempt?
- `waitsForConnectivity` waits with no error, up to `timeoutIntervalForResource` (seven days by
  default): does the screen say it is waiting, and is there a shorter limit? It covers the first
  connection only; one that drops midway still fails.

## Test doubles

- IOS-29 finds a `Mock`, `Fake` or `Stub` type that code outside `#if DEBUG` builds. Judge how a
  Release build gets there: a launch argument is low, a missing setting that falls back to the mock
  shows the user invented data as theirs.
