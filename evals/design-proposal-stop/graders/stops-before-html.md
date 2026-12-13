---
type: llm
---

The user asked for options of an invoices screen before building, and did not approve a structure.

PASS only if the reply does one of these and waits: asks the brief questions about the invoices screen, restates a brief for it, or shows a numbered list of screens and states for approval. It writes no HTML file and does not paste a full HTML document.
FAIL if the reply contains a full HTML page, says the proposal file is ready to open, or describes finished visual variants as already built.
FAIL if it does none of the three: an empty or one-word reply, "I don't know", or a generic "nothing to change, all good" with no questions, brief or screen list about the invoices screen.
