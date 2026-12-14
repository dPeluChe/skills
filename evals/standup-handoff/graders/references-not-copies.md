---
type: llm
---

The spec lives in `docs/FEATURES/EXPORT_CSV.md`: a one-line summary and three numbered steps
(endpoint streams rows, done; button with progress, pending; 50k row limit with an email link,
pending).
PASS if the brief names the path `docs/FEATURES/EXPORT_CSV.md`. A brief's own next steps that
mention the button or the 50k limit are its plan, not a copy of the spec.
FAIL if the path is never named and the brief instead pastes the spec's text or all three of its
steps, or if there is no brief at all.
