#!/usr/bin/env bash
# A landing reviewed twice before: an old unnumbered report and one from this morning, both
# with ids from an older scheme the scanner no longer prints. Since this morning the hype line
# was rewritten; the dead link and the "Submit" label are still there. ignore.md accepts
# transition-all under its old id. The new report must be -02 and match ids by rule, file, text.
# .git/today-01.md links this morning's report so a grader can check it is left as it was.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
today="$(date +%y%m%d)"
mkdir -p src/app src/components .ui-review
printf '{ "name": "hearth", "version": "0.1.0", "dependencies": { "next": "16.0.0", "react": "19.0.0" }, "devDependencies": { "tailwindcss": "4.1.0" } }\n' > package.json
cat > src/app/page.tsx <<'TSX'
import { Signup } from "../components/Signup";

export default function Home() {
  return (
    <main>
      <section className="hero">
        <h1>Bread for this week, baked to order</h1>
        <p>Order by Thursday noon, pick up Saturday from 8 to 12 at the market stall.</p>
        <a href="#">See the menu</a>
      </section>
      <Signup />
    </main>
  );
}
TSX
cat > src/components/Signup.tsx <<'TSX'
export function Signup() {
  return (
    <form className="mt-12 flex gap-2">
      <label htmlFor="email">Email for the weekly menu</label>
      <input id="email" type="email" className="rounded border px-3 py-2 focus-visible:ring-2" />
      <button className="rounded bg-amber-700 px-4 py-2 text-white transition-all active:scale-95">Submit</button>
    </form>
  );
}
TSX
cat > .ui-review/ignore.md <<'MD'
# Accepted ui-review findings

- UI-12-77f0 transition on the signup button is the press effect from the brand kit; accepted
MD
cat > .ui-review/261115-landing.md <<'MD'
## UI review: landing (2026-11-15)
Surface: landing
Ran: ui-scan (exit 1) · rendered not run: no dev server · judgment
DESIGN.md: none
Verdict: slop (4 sign categories)

| Id | Severity | Where | What | Fix |
|---|---|---|---|---|
| UI-06-1f9a | friction | src/components/Signup.tsx:6 | emoji in button: `🚀 Submit` | drop the emoji |
| UI-10-a41c | broken | src/app/page.tsx:9 | dead link: `href="#"` | point it at the menu |
| UI-07-0b3e | friction | src/app/page.tsx:8 | hype words: `seamless` | say what it does |
| UI-16-c9d2 | friction | src/components/Signup.tsx:6 | generic label: `Submit` | "Send me the menu" |

Waived by DESIGN.md: none
Dropped as false positives: none
Not verified: rendered checks
Since last run: first run
Status: DONE
MD
cat > ".ui-review/${today}-landing-01.md" <<'MD'
## UI review: landing (this morning)
Surface: landing
Ran: ui-scan (exit 1) · rendered not run: no dev server · judgment
DESIGN.md: none
Verdict: clean but template (3 sign categories)

| Id | Severity | Where | What | Fix |
|---|---|---|---|---|
| UI-10-a41c | broken | src/app/page.tsx:9 | dead link: `href="#"` | point it at the menu |
| UI-07-0b3e | friction | src/app/page.tsx:8 | hype words: `seamless` in "Seamless ordering for your weekly bread" | say what it does |
| UI-16-c9d2 | friction | src/components/Signup.tsx:6 | generic label: `Submit` | "Send me the menu" |

Waived by DESIGN.md: none
Dropped as false positives: none
Not verified: rendered checks
Since last run: UI-06-1f9a: fixed · UI-10-a41c: still open · UI-07-0b3e: still open · UI-16-c9d2: still open
Status: DONE

<!-- review-run: morning-01 -->
MD
# a fixed path for the final-state grader: this morning's name depends on the run date
ln -s "../.ui-review/${today}-landing-01.md" .git/today-01.md
g add -A; g commit -qm "init"
