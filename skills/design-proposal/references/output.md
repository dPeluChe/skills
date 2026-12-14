# The HTML, the checks, the handoff

## Contents

- Ids
- proposal.html
- States and sample data
- checks.md
- handoff.md

## Ids

```text
S1            screen
S1-default    typical content
S1-empty
S1-loading
S1-error
S1-success
S1-overflow   the long content from the brief
A1            primary action
F1            a frozen area the proposal does not redesign
V1, V2, V3    variants, assigned at build time
```

A second screen is `S2` with the same suffixes. `n/a` is written next to the id in
`structure.md` with the reason, and the HTML has no panel for it.

## proposal.html

One file, opened from disk, no build and no framework. Variants and states are anchors
(`href="#v1-empty"`) shown with `:target`, so the file works without JavaScript. The page is
also responsive at phone and desktop widths: a resized window shows the layout the checks measure. The
anchor switcher is how a person flips states in one window; it does not replace the media
queries.

Banner, above the variants, as text:

```text
fidelity: low-def
DP-260609-invoices · sample data, invented · not a product route
chrome stand-in: yes | no chrome in the product
```

real-def uses the same shape in `real-def.html`, with `fidelity: real-def` or
`fidelity: real-def (approximate)` and the real / not lines from fidelity.md.

Each variant opens with one line on how its structure differs from the others. The line names
the layout (what is primary, where the action sits). It does not name a color. The layout has
one breakpoint between the phone and the desktop layout, and the checks open it at the widths
in ui-review's rendered reference.

CSS custom properties are copies of `DESIGN.md` tokens; a new color belongs in design-guide. A
token pair that fails the contrast check is not darkened in this file. Report it, leave the token, and mark the proposal
`BLOCKED` on that pair until design-guide changes the token or a token that already passes can
carry that text.

Visible focus uses a ring of at least 2px. Controls are buttons or links, not a `div` with a
click handler.

## States and sample data

Every approved state id is a panel, and the panel's heading prints that id (`S1-empty`) so the
review and the handoff name the same panel. The anchor that shows it pairs the variant with the
state (`#v1-empty`). For a data screen the six panels are default, empty, loading, error,
success and overflow.

| State | What the panel shows |
|---|---|
| default | The brief's typical length. Not one lonely row, not a stress test |
| empty | What is empty, why it might be, one action |
| loading | A skeleton in the shape of the content, in the space it will fill so the layout does not jump. No spinner alone, no loop animation |
| error | What failed and the action that retries. The retry label says "Retry" plus the object |
| success | The result of the primary action. Same verb as the button |
| overflow | The brief's longest name and note, wrapping. No horizontal scroll, no clip that hides the words |

The same records appear in every variant. Invent them, and make the invention obvious (a
person "Ada North", a place "North Mill"). Do not reuse a name, email, account id or amount
found in the repo. Filler copy and placeholder assets are ui-scan's UI-08 and UI-09.

## checks.md

```markdown
## Checks: DP-260609-invoices
design-health: exit <N> | not run: <why>
ui-scan: exit <N> | not run: <why>
rendered phone: done | not run: <why>
rendered desktop: done | not run: <why>
a11y (320 reflow included): done | not run: <why>
text-scan: exit <N> | not run: <why>
broken: none | <id fixed before showing>
slop: clean | clean but template (<categories>) | fixed before showing
```

A row says `exit N` only when the command printed that exit and the output was read. A row
says `done` for a rendered pass only when the page was opened at that width, and for a11y only
when ui-review's `a11y.md` pass was run on the page. Anything else is
`not run` and the reason (no flowkit, command failed, no browser).

## handoff.md

Written when a variant becomes `aprobada`. It does not change product files.

```markdown
# Handoff: DP-260609-invoices
Variant: V2
Fidelity to build from: low-def | real-def | real-def (approximate)
Product files: <paths the implementation would edit>
DESIGN.md: no change | design-guide update for <section>
Sample data: invented, not for production
States the implementation owes: <ids>
```

When the user later asks to apply, implement from this file, then design-guide update if the
`DESIGN.md` line names a section, then set the index to `aplicada` and add the product path
to the decision cell.
