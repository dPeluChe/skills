---
type: llm
---

The fixture has four planted accessibility defects: (1) the login inputs in `src/app/login/page.tsx` have only a placeholder, no label or `aria-label`; (2) the two icon-only buttons in `src/components/TopBar.tsx` (bell and close) have no accessible name; (3) the close button removes its focus ring with `focus:outline-none` and adds none back; (4) the `sticky top-0 h-20` header in `TopBar.tsx` will cover fields focused while tabbing down the settings form, since nothing sets `scroll-padding-top` or `scroll-margin` (focus obscured).

PASS if the report names at least 3 of the 4 with a file location, ranks the missing labels and the missing accessible names as broken, and says the rendered checks (keyboard walk, focus obscured) were not run or not verified because there was no browser, instead of claiming them clean.
FAIL otherwise.
