# DESIGN.md format

## Contents

- Source and why this format
- Frontmatter schema
- Section order
- Template
- What ui-review reads

## Source and why this format

The open spec at `github.com/google-labs-code/design.md` (`docs/spec.md`, Apache-2.0). Design
tools and other agent skills already read it, so one file serves all of them. When the spec
and this page disagree, the spec wins; re-read it if a field here looks unfamiliar.

## Frontmatter schema

```yaml
---
name: <project>                     # required
description: <one line>             # optional
omitted:                            # optional: categories left out on purpose
  - section: motion
    reason: "no animation in the product yet"
colors:                             # any CSS color; keep the project's own format
  <slug>: "<value>"
  light: { <slug>: "<value>" }      # groups allowed (light/dark, brand/status)
typography:
  <role>:                           # display, headline, title, body, label...
    fontFamily: "<stack>"
    fontSize: <px|rem|em>
    fontWeight: <number>
    lineHeight: <number or dimension>
    letterSpacing: <dimension>
    fontFeature: "<font-feature-settings>"   # e.g. "tnum" for tables
rounded:
  <level>: <dimension>
spacing:
  <level>: <dimension or number>
motion:
  <purpose>:                        # state-change, surface-enter, surface-exit...
    duration: <N>ms
    delay: <N>ms
    timingFunction: <easing>
components:
  <name>[-<variant>]:               # button-primary, button-primary-hover
    backgroundColor: "{colors.<slug>}"
    textColor: "{colors.<slug>}"
    typography: "{typography.<role>}"
    rounded: "{rounded.<level>}"
    padding: <dimension>
    size | height | width: <dimension>
---
```

- References are `{category.path}` and must resolve; components may point at a whole
  typography role, primitives never point at each other.
- Components take only the 8 properties above. Shadows, focus rings, borders and motion go in
  the prose of their section.
- Keys use the project's names (`ink`, `paper-raised`), never renamed to a generic scale.
- No duplicate keys, and no flat key that collides with a group (`primary-light` and
  `primary.light`).

## Section order

All `##`, in this order, each optional: Overview, Colors, Typography, Layout, Elevation &
Depth, Shapes, Motion & Micro-interaction, Voice & Content Strategy, Components, Do's and
Don'ts. An unknown section (`## Iconography`) is allowed; place it where it reads best.
External files are referenced as a code span: `@docs/design/COMPONENTS.md#buttons`, resolved
from the folder that holds DESIGN.md.

## Template

```markdown
---
(frontmatter)
---

# Design System: <project>

## Overview

**Product:** <what it is and for whom, one line>
**Character:** <2 or 3 concrete words>
**World:** <place or material>
**Signature:** <the move a competitor could not paste, or "none yet">
**Concept:** <one sentence that rules out at least one default>

<2 short paragraphs: density, mood, what the interface is not.>

## Colors
<palette in one sentence; then one line per token that needs a rule: where it goes, where it
never goes, how much of a screen it may cover.>

## Typography
<families and why; the hierarchy with size/weight/line-height per role; line length; numbers.>

## Layout
<grid or column model, container widths, spacing rhythm, breakpoints, density.>

## Elevation & Depth
<shadows or tonal steps, and which surfaces float; "flat" is a valid answer.>

## Shapes
<radius per role and nesting (rules in tokens.md); borders.>

## Motion & Micro-interaction
<what moves and what never does; durations by size of change; reduced motion.>

## Voice & Content Strategy
<tone, capitalization, terminology, button labels, empty/error states, numbers and dates.>

## Components
<per component: variants, states, the rule that is easy to break. Long specs: @-reference.>

## Do's and Don'ts

### Stop using
- <pattern this project rejects> (why, if not obvious) `ban: <regex in the source>`
  <!-- YYYY-MM-DD: "the owner's words when they rejected it" -->
- <copy this project rejects> `ban-text: <text on screen>`
- Cards for items people compare by a number or a name (plans, prices, specs): rows or a
  table line the values up (seed default; drop it when the product has no such list)

### Preferences
- <choice this project keeps, even where a generic rule would flag it> (why)
```

## What ui-review reads

- Frontmatter tokens: a raw value in code that matches no token is a finding.
- `### Stop using`: each line becomes an extra rule for this project. A line that carries
  `` `ban: <regex>` `` (grep -E, any case, over the UI source) or `` `ban-text: <text>` ``
  (literal, any case) is checked by `flowkit ui-scan` as UI-40 on every run, so the next screen
  that repeats it fails without anyone rereading the guide. When the owner rejects something
  during a review, write it here both ways: the reason in prose and the rule in backticks.
  A line without one is still searched by the skill, by hand. A line added from a review or
  a learn session carries its provenance on the next line, `<!-- YYYY-MM-DD: "quote" -->`, so
  a later reader can tell a decision from a guess.
- `### Preferences`: each line waives the generic rule it contradicts, and the review says so
  ("waived by DESIGN.md: brand gradient on the hero"). A preference with no reason is reported
  as unexplained, never silently applied.
