# Choosing and checking token values

## Contents

- When these apply
- Color
- Typography
- Spacing, radius, sizes
- Depth
- Motion
- Checks before writing

## When these apply

Seed mode, and any token the project has no system behind. In scan mode, record what the
code does; a value outside these ranges goes in the report as a suggestion, not into the guide.
These are starting ranges from working design systems, not laws, and they fill only what an
existing brand leaves open: its logo colors, faces and manual win over every range here.
ui-review cites the figures below by section instead of restating them.

## Color

Work in OKLCH: lightness (L), chroma (C) and hue (H) move independently, so one channel can be
fixed without breaking the others.

**Neutrals** (most of the screen):
- H leans toward the brand's main color, or stays graphite (C at most 0.004) when there is
  none. Apps and dashboards default to graphite.
- C 0.002 to 0.006 on light surfaces, 0.003 to 0.014 on dark; never above 0.02 on a surface.
- At most 3 neutral families, one temperature. Never pure grey with R=G=B next to tinted ones.
- L by role, light: page 0.975, card 0.995, raised 0.945, text 0.22 / 0.44 / 0.52. Dark: page
  0.19, card 0.215, raised 0.255, text 0.94 / 0.72 / 0.645. These steps keep muted text at
  4.5:1 or better on those three surfaces only; a surface in between (hover, selected row,
  zebra) gets its own component pair so `design-health` measures it.

**Accent**: the brand's color when there is one. With none, choose it from the product, then
check it against the defaults: the violet-to-indigo family (H 250 to 310 with high chroma) and
a warm accent on warm neutrals (cream with terracotta) are what generators reach for, so they
need a reason from the brand. It covers a few percent of a screen; in an app, the primary
color stays under ~10% of the area.

**Status**: success H 140 to 160, warning H 70 to 90, error H 20 to 35, turned up to 15 degrees
toward the palette's hue. A status mark needs 3:1 against its surface, status text 4.5:1.

**Dark mode**: remap the ramp, never invert it; brand chroma 20 to 30% lower at the same hue;
elevated surfaces lighter, shadows black.

**Mood to ranges** (from brief words to numbers, never to a hue): calm = narrow L span, low C;
bold = wide L span, one high-C accent; quiet = field L at least 0.95, accent C at most 0.12.

## Typography

- The brand's own face first, licensed for the web. With none, pick from what the product's
  world uses (its signs, papers and screens), and discard the first family that comes to
  mind: it is everyone's default. For a landing, never seed with one of the faces in
  ui-review's UI-32: propose two or three open-licensed faces, each with the reason it fits
  this brand, and let the owner choose. The reason goes in Typography. Serve faces from the
  project's own domain (`@fontsource`, `next/font`, files in the repo), not hotlinked from
  fonts.googleapis.com: it is faster, and hotlinking sends each visitor's IP to Google, which
  a German court found unlawful (LG München I, 3 O 17493/20, 2022). In an app, Inter or the system stack is fine.
- One family, or two that are clearly different. Check `tabular-nums`, weights 400 and 500, and
  the language's glyphs (accents, ñ) before choosing.
- **Type scale.** At most 5 sizes per screen. Starting scale: meta 12/16, secondary 14/20, body
  16/24, title 28 to 36 desktop and 28 to 32 mobile at line-height 1.15, hero 56 to 72 desktop
  and 40 to 44 mobile at 1.05 to 1.1. Steps up to body may sit close (12, 14, 16: weight and color carry the hierarchy);
  from body up, each step at least 1.25 times the one below.
- Tracking: 0 below 28px, -0.01em from 28 to 47px, -0.022em from 48px, +0.08em for capitals.
- Body 400; 600 to 700 only for titles, labels and one value per block. Body line length 45 to
  75 characters.

## Spacing, radius, sizes

- Spacing on a 4px base: 4, 8, 12, 16, 20, 24, 32, 40, 48, 64, 80, 96, 128. Inside a control
  4 to 12; related items 8; between groups 12 to 24 (at least twice the gap inside a group);
  between sections 32 to 64 (landing 80 to 128).
- **Radius and controls**, one table for both skills:

  | Role | Value | Rule |
  |---|---|---|
  | Tag, badge | 4 to 6px | |
  | Input, button | 6 to 10px | |
  | Card | 8 to 16px | from the Character ("exact" 2 to 6, "soft" up to 24 or pill), never the card's size |
  | Panel, dialog | 12 to 20px | |
  | Radii in a project | at most 4 values, `0` and pill aside | ui-scan UI-19 counts them |
  | Padding | at least the radius | ui-scan UI-33 |
  | Nested radius | inner = max(4, outer minus padding), never above the outer | |
  | Hit area, touch | 44pt iOS, 48dp Android, 44px web with a coarse pointer | Apple HIG, Material |
  | Hit area, mouse | 24px floor (WCAG 2.5.8); 40px is the kit default for buttons | |
  | Input text on a phone | 16px or more, or iOS zooms on focus | |

  Horizontal padding about twice the vertical.

## Depth

Choose one and write it down: tonal steps plus hairlines (default on dark), or shadows tinted
to the neutral hue: small `0 1px 2px` at 5% opacity, floating `0 8px 24px` at 6%. No layer
with blur over 28px or opacity over 0.16. Shadows only on what truly floats.

## Motion

Name tokens by purpose and keep durations by size of change: press, hover, color 100 to
160ms; tooltip 125 to 200ms; dropdown 150 to 250ms; modal and drawer 200 to 500ms; toast about
400ms; page or shared element 300 to 400ms. Anything else stays under 300ms. Exits 20 to 30%
shorter than entries.

- Easing: enter and exit with ease-out, move on screen with ease-in-out, hover and color with
  `ease`, constant motion linear. Never ease-in: it starts slow, right when the user is
  watching. Seed curves: `--ease-out: cubic-bezier(0.23, 1, 0.32, 1)`,
  `--ease-in-out: cubic-bezier(0.77, 0, 0.175, 1)`, `--ease-drawer: cubic-bezier(0.32, 0.72, 0, 1)`.
- Scale from 0.9 to 0.97 with opacity 0, never from `scale(0)`; a press scales to about 0.97.
  Popovers grow from their trigger (`transform-origin`), modals from the center.
- Nothing triggered from the keyboard animates (shortcuts, command palette, focus, arrows),
  nor what people see a hundred times a day (tabs, rows, internal routes), nor data unless a
  value really changed by the user's action.
- Fast, repeatable UI uses transitions, which can be redirected mid-way; keyframes restart
  from zero when interrupted. No state waits for an animation to end.
- Animate transform and opacity, never width, height, top, left or margin. Honor
  `prefers-reduced-motion`: keep opacity and color, drop the movement.

## Checks before writing

- Every text and surface pair the guide names reaches 4.5:1 (3:1 for large text, icons,
  borders and focus rings), in light and dark when both exist.
- Peers (tags, chart series, categories) share C and differ in H, and neighbours also differ
  in L by 0.1 or more: hue alone fails color-blind readers (WCAG 1.4.1). A chart adds a cue
  that is not color (a direct label, a marker shape or a dash pattern).
- Ramps keep one hue or drift one way, at most 8 degrees per step.
- Two colors closer than a just-visible difference (OKLCH distance under 0.02 in apps) are one
  token.
- Nothing invented: every token in a scan-mode guide exists in code.
