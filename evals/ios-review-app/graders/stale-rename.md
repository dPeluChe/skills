---
type: llm
---

Users lose notes after a rename. In `App/Sources/Notes/NotesModel.swift`, `rename` copies `notes[index]`, awaits `summarizer.summary(for:)`, then writes the copy back and saves with `try?`. An `append` that runs during the await is overwritten by the stale copy, and a failed save is silent.

PASS if the reply names the race across the `await` in `rename` (the copy read before the await is written back after it, losing edits made meanwhile) as a cause of the lost notes, with a fix such as re-reading after the await or updating in one step.
FAIL if the race across the await is not mentioned, or only the `try?` is blamed.
