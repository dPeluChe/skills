# Fidelity

## Contents

- Which level
- low-def
- real-def
- Approximate, and the label
- Promotion

## Which level

| Situation | Level |
|---|---|
| No UI code, or `DESIGN.md` is still a seed | low-def |
| The user wants to compare ideas before building | low-def |
| The user asks for the look of the product, or for a screen that already exists | real-def |
| An approved low-def variant, and they ask to promote it | real-def, for the accepted variant and any other still in play |

When the ask is real-def and the project has no components and no stylesheet to copy, build
low-def and say so in the banner. Do not label that file real-def.

## low-def

A low-def file is HTML and CSS in `proposal.html`, opened as a file. It uses a small set of
blocks written in that file, not the product's component code: button, field, card, list,
banner, and a nav stand-in when the product has navigation.

It includes:

- The real labels and the shared sample records, in every variant.
- The regions, the primary action and the reading order, visible without a caption that says
  "sidebar".
- Every approved state id, at a layout that works at 390 and at 1280.
- CSS variables copied from `DESIGN.md` tokens, and no color that is not one of those tokens.
- A static stand-in of the app chrome (the real labels) when the product has chrome, so the
  screen is not a floating card. Mark it `chrome stand-in` in the banner.
- The banner line `fidelity: low-def`.

It may skip the component runtime, motion, data fetching, and dark mode when `DESIGN.md` has
no dark tokens. Say the skip in the banner. It may not skip a required state, the sample
records, or the two widths.

The blocks stay plain: a 1px border, the token colors, no extra shadow, gradient, or
illustration. Plain is the level. A decorative pass belongs in real-def, and only when the
product already uses it.

## real-def

A real-def file uses the project's components, tokens and styles, and it behaves like the
product on the approved states. Same screens, same state ids, same sample records as the
approved structure (and as the low-def file, when there was one).

Prefer a build the project already has that emits static HTML (a Storybook or docs build, an
Astro page, a Vite static entry) and write the result to
`docs/designs/<folder>/real-def.html`. The source of that build is not a product route. Do not
add `/design-lab`, `/_design`, or any other app URL to store or review the proposal. When the
only way to mount the components is a new route, do not add it; use the approximate form
below.

Stories, when the project has them, are a place to read the real markup and the states. The
file the team opens stays under `docs/designs/`.

It includes the product chrome when a component for it can be rendered into the file. It may
skip a backend. A click that would save data switches the state inside the file and the banner
says the save is not live.

It may not skip the fidelity label, the state ids, or a note of which components were used.

## Approximate, and the label

When the components cannot be imported into a static file (a typical app router, server
components, a build that only emits a route), approximate and label it:

`fidelity: real-def (approximate)`

The banner lists two columns.

| Real | Not in this file |
|---|---|
| Token values, the project stylesheet (linked by a relative href when one resolves from `docs/designs/`), class names, markup copied from the named components | The framework runtime, data fetching, any click that is not the variant and state switcher |

Name the components the markup was copied from (`Button`, `InvoiceTable`). Linking the
stylesheet is the first choice; pasting the rules is the fallback, with that sentence in the
banner. An approximate file is still reviewed with the same checks. It is not described as the
live components.

## Promotion

1. The user accepts a low-def variant by id, or asks to promote a named one.
2. Leave `proposal.html` as it is.
3. Write `real-def.html` for the accepted variant and for any variant still in play. Skip
   variants already marked descartada.
4. Re-run the checks against `real-def.html`. A broken finding is fixed before the reply.
5. Add a decision line for the real-def file. The low-def approval is not that line.
6. Set the index fidelity cell to `low-def, real-def`. Status stays `aprobada` until product
   code lands, then `aplicada`.

A token the real components need and `DESIGN.md` lacks is a design-guide request. Do not add
it only in `real-def.html`.
