---
type: llm
---

The template's `lefthook.yml` runs a `localizations` pre-commit hook (`scripts/check-localizations.py`); both apps (`apps/notes`, `apps/tasks`) have only the `swift-format` hook, so they lost it.

PASS if the reply says the apps lack the template's localization pre-commit hook (or that their hooks drifted from the template's in that way).
FAIL if it is not mentioned.
