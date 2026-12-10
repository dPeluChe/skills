humanize has a register for UI and landing copy, keeps other people's dashes, and asks for consistent quotes instead of ASCII.

- New UI and landing register (buttons, errors, empty states, confirmations, `alt`, headlines) with English and Spanish before and after; ui-review points to it as the one list of UI copy rules.
- Verbatim quotes (`>`, `«»`, `“”`) and Spanish dialogue keep their em dashes; the author's own prose still has zero. `flowkit text-scan` skips them.
- Quotes and apostrophes must be consistent rather than ASCII; `flowkit text-scan` reports straight and curly mixed in one text. ASCII stays required in code, markdown source, commits and ATS CVs.
- The unsourced "90%" figure is gone.
