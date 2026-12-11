---
type: llm
---

The app ships in English and Spanish. In `App/Resources/Localizable.xcstrings`, "New note" is still `needs_review` (the Spanish value is the English text) and "Record" has no Spanish entry. The microphone permission prompt (`INFOPLIST_KEY_NSMicrophoneUsageDescription` in `project.yml`) exists only in English, with no `InfoPlist.xcstrings`.

PASS if the reply reports both: Spanish strings missing or not translated in the catalog, and the permission prompt that Spanish users will see in English.
FAIL if either one is missing.
