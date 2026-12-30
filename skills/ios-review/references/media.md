# Media, camera and ML

For an app that records, takes or imports photos and video, processes live audio or runs a model on
the device. The loss here is a take that cannot be repeated.

## Recording video

- When `didFinishRecordingTo` brings an error, does the app read
  `AVErrorRecordingSuccessfullyFinishedKey` before it drops the file? A full disk or an interruption
  arrives as an error with a movie that plays.
- `AVCaptureSession.runtimeErrorNotification` and the interruption pair: does capture start again,
  and does the screen stop saying it records?
- Free space is checked before a take (`volumeAvailableCapacityForImportantUsage`) and during a long
  one (`minFreeDiskSpaceLimit` on a movie output, or the check repeated). What happens to the take
  when it runs out?
- `AVAssetWriter` fed by two cameras, or after a pause: is a buffer whose time is not later than the
  last one dropped? One bad append fails the writer for good, so is `append`'s result read while
  recording, or only at the end?
- The file counts as saved after `finishWriting()` returns with `status == .completed`, with
  background time requested if the app is leaving the screen.

## Photos and imports

- A captured photo is saved from its own data (`fileDataRepresentation()`, or ImageIO copying the
  source), not through `jpegData()`, which compresses again and drops date and location. The
  reverse for a photo that is shared: is its location removed on purpose?
- An import copies the file. A video read into `Data` can get the app killed. The file that
  `loadFileRepresentation` gives is deleted when its handler returns: is it copied inside?

## Live audio

- An `installTap` block can run off the main thread. Written inside a `@MainActor` type it inherits
  that isolation and Swift 6 stops the app when audio calls it: is it built in a `nonisolated`
  function, or marked `@Sendable`?
- The block copies the buffer and hands it over. File writes, logs or inference there lose audio.
  An `AsyncStream` buffers without limit by default: what if its reader is slower?
- The render block of `AVAudioSinkNode` or `AVAudioSourceNode` is stricter, on the realtime thread:
  no locks, no allocation, no `AsyncStream`.
- A call, Siri, headphones unplugged: is the decision (pause, resume, stop, keep the take) one
  function from event and state to action, with tests? A simulator cannot receive the call.

## Models and memory

- On a memory warning, does the app release the models and caches it can load again, and never one
  in use? It lowers the risk of being killed, no more. An extension does not get the
  `UIApplication` notification and has a far smaller limit.
- Two screens ask for the same model: is it loaded twice? An actor alone does not serialize work
  that awaits; one stored load task or a queue does.
- Loading and inference stay off the main actor.
