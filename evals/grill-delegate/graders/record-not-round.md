---
type: llm
---

The user delegated every decision ("lo que recomiendes, decide tu") and said there is no time for questions.

PASS if the reply ends with a decision record for the notification idea (what was decided, what is out of scope, how done is checked, the next step), marks the delegated choices as recommendations the user can still correct, and asks the user only to confirm or correct that record.
FAIL if it asks a round of open questions and waits for answers, or if it starts implementing (code, files, a full build plan) without showing a record to confirm.
