# Signs catalog

Reviewed: 2026-12-02. Refresh by 2027-03-02: generate one screen from a one-line prompt with a
current model, list what it reached for, and add what is new. Defaults move; a catalog that is
not refreshed starts flagging last year's tells and missing this year's.

## Contents

- How to read a sign
- Auto (flowkit ui-scan)
- Auto, needs the rendered page
- Judgment
- Not signs on their own
- Sources

## How to read a sign

A sign is a default, not a crime. One gradient is a choice; a violet gradient, gradient text,
a glow, a pill badge over the headline and three icon cards on one page is a cluster. Count
categories, not hits. Any sign a DESIGN.md Preference covers is waived, with the quote.

Each row has a kind. A **defect** has an objective test (the WCAG criterion or the measured
failure named in its cell) and keeps its severity anywhere. A **signal** is taste: a default
generators reach for, observed when the catalog is refreshed (date above); **house** marks a
preference of this catalog's owner. A signal never goes above polish on its own: a cluster
shows in the Style line. **owner** is a rule the project wrote in DESIGN.md (UI-40), at the
severity it set.

## Auto (flowkit ui-scan)

| Id | Sign | Kind | Default severity | Usual fix |
|---|---|---|---|---|
| UI-01 | Violet or indigo gradient, default indigo hex | signal | polish | the brand's accent, or one chosen for this product (design-guide tokens.md Color) |
| UI-02 | Gradient text | signal | polish | solid text; weight or size for emphasis |
| UI-03 | Colored stripe on one edge of a card | signal | polish | drop it, or let it carry status |
| UI-04 | Colored glow shadow | signal | polish | neutral shadow tinted to the surface, or none |
| UI-05 | Blur orbs, glass blobs behind content | signal | polish | remove; real overlays only |
| UI-06 | Emoji in a heading, button, nav or list item | defect: screen readers read its name aloud (WCAG 1.1.1) | friction | one icon set, `currentColor` |
| UI-07 | Hype words (seamless, next-gen, supercharge). Stricter than humanize, which waits for 2 in a paragraph: UI copy is a headline or a button, so one such word is the whole claim | signal | polish | say what it does, with a number |
| UI-08 | Filler copy (lorem ipsum, "Feature one") | defect: content | broken in a release | real content |
| UI-09 | Placeholder images (unsplash, picsum) | defect: content | friction | real product images or none |
| UI-10 | `href="#"`, empty click handler | defect: WCAG 2.1.1 | broken | wire it or remove it |
| UI-11 | Focus outline removed with no replacement | defect: WCAG 2.4.7 | broken | `focus-visible` ring, 2px, 3:1 |
| UI-12 | `transition-all` | signal | polish | list the properties that change |
| UI-13 | Animating width, height, top, left, margin | defect: layout reflow on every frame | friction | transform and opacity |
| UI-14 | Idle loops (bounce, ping, infinite) outside loaders | signal | polish | motion only in answer to an action |
| UI-15 | Social proof with no source ("Trusted by 10,000+", "4.9★ from 10k users"); a rating on a product card is data, not a claim | defect: an invented claim | broken if invented | sourced number or none |
| UI-16 | Generic action label (Submit, OK, Yes) | defect: unclear purpose (not a WCAG failure: 2.4.6 accepts a short label that names the action) | friction | verb plus object (humanize registers.md, UI and landing) |
| UI-17 | Native `alert` / `confirm` / `prompt` | defect: blocks the page, cannot be styled | friction | the project's modal or dialog; never ships |
| UI-18 | 800 or 900 weight outside display text | signal | polish | 400 body, 600 to 700 for one value per block |
| UI-19 | More than 4 distinct radii in the project | signal | polish | at most 4 radii by role (design-guide tokens.md, Radius and controls) |
| UI-20 | Animation with no reduced-motion guard: a motion library without its config, or `@keyframes`, GSAP, Lottie or Tailwind's `animate-spin`, `animate-pulse`, `animate-bounce`, `animate-ping` and `animate-[...]` (loaders aside, with the count) and no `prefers-reduced-motion` anywhere (a candidate; confirm in the browser) | defect: WCAG 2.3.3 | friction | `<MotionConfig reducedMotion="user">`; a `prefers-reduced-motion: reduce` block or `motion-safe:` that swaps slides and scales for a fade |
| UI-21 | Native `title` tooltip on an element | defect: no touch or keyboard (WCAG 1.4.13) | polish when it repeats visible text; friction when it is the only copy; broken when that copy is the reason of a failure or a cut-off value | the project's tooltip: shows on hover and focus, flips to stay on screen |
| UI-22 | Icon next to a label that repeats it (plus icon + "Add user") | signal | polish | keep both, icon `aria-hidden="true"`: an icon with a visible label is easier to recognize than either alone |
| UI-23 | Table rows without zebra striping or row dividers | signal (house) | polish | alternate rows (`even:bg-*`) or dividers with a hover; a tinted row is its own component pair, so muted text keeps 4.5:1 on it |
| UI-24 | Table or list with no empty state | defect: dead end | friction | a state that names what is empty, why, and one action |
| UI-25 | `<img>` without `loading` (or a priority flag for the hero), or with no reserved space (no `aspect-*` class, `width`/`height` or fixed size) | defect: layout shift (CLS) | polish without `loading`; friction with no reserved space (the page jumps when it loads) | `loading="lazy"` below the fold; `aspect-*` or `width`/`height` on every image, or the framework image component |
| UI-26 | Hardcoded inline style or arbitrary value (`style={{ color: "#333" }}`, `bg-[#333]`); a one-off size (`text-[10px]`) is not reported | signal | polish | a class or token from the project's CSS or theme |
| UI-27 | Tracked image over 500 KB | defect: page weight | friction (broken over 2 MB) | resize to the shown size, compress, webp or avif |
| UI-28 | Grid of cards, each a tinted icon tile over a title and a short description | signal | polish | see **Cards** below: one of the alternatives, chosen by what the content has |
| UI-29 | "How it works" strip: three numbered steps, icon, title and a generic line | signal | polish | make the page do the step, see **Process strips** below |
| UI-30 | Horizontal scroll area (`overflow-x-auto`) that is not a data table or a focusable region | defect: WCAG 1.4.10 | friction | wrap into rows or a grid; carousels and wide data tables: see **Scrolling** below |
| UI-31 | A scroll box inside the page: a bounded height or a sidebar with its own `overflow-y` (dialog, sheet and drawer bodies excepted) | defect: scroll trap | friction | let the page scroll; a long sidebar collapses its groups. See **Scrolling** below |
| UI-32 | A face agents reach for on a landing (the list is `_UI_FONTS` in flowkit's ui-scan); a face DESIGN.md's typography tokens declare is skipped | signal | polish; by surface in surfaces.md | the brand's face, or one chosen for it, self-hosted, with the reason in DESIGN.md. See **Typography** below |
| UI-33 | Padding smaller than the corner radius on a card (`rounded-3xl p-4`): the content crowds the curve | signal | polish | padding at least the radius, or a smaller radius (design-guide tokens.md) |
| UI-34 | `sticky` + `top-*` without `self-start`: in a flex or grid row the element stretches to its parent's height and never sticks | defect: never sticks | friction once the rendered check confirms it | `self-start` (`align-self: start`) on the sticky element |
| UI-35 | `ease-in` on UI motion (class, CSS or `ease: "easeIn"`) | signal | polish | design-guide tokens.md Motion |
| UI-36 | An entrance from `scale(0)` (`scale-0`, `scale: 0`) | signal | polish | design-guide tokens.md Motion |
| UI-37 | `100vh` or `h-screen`: on a phone the browser bar covers the bottom of it (desktop app: see surfaces.md) | defect: cut off on phones | friction on a page used on phones | `dvh` or `svh` (`h-dvh`, `min-h-svh`) |
| UI-41 | `will-change` set for good (`will-change-transform`, `will-change: transform` with no hover, focus or animation scope) | defect: holds a compositor layer and its memory for the page's life | polish | set it only while the change runs (`hover:will-change-transform`), or drop it |
| UI-42 | Animating `blur()` or `backdrop-filter` (transition, motion props) | defect: repaints the blurred area on every frame | friction on a large surface | animate opacity over a fixed blur; small radius, one shot |
| UI-43 | A frame loop (`requestAnimationFrame(tick)`) in a file with no `cancelAnimationFrame` | defect: keeps painting after the component unmounts | friction | keep the id and cancel it on unmount or when the work is done |
| UI-44 | `tabindex` above 0 | defect: WCAG 2.4.3 focus order | friction | `0` or the element's place in the DOM |
| UI-45 | Paste blocked on an input (`onPaste` with `preventDefault`) | defect: WCAG 3.3.8 for passwords and codes; blocks password managers | friction | let paste through; validate the value |
| UI-46 | `<video autoplay>` without `muted`, or `<audio autoplay>` | defect: WCAG 1.4.2 audio control | friction | `muted` plus `playsInline`, or play on a click |
| UI-47 | A trigger with `aria-controls` and no `aria-expanded` (tabs excepted) | defect: WCAG 4.1.2 state not exposed | friction | `aria-expanded` bound to the open state |
| UI-48 | Content shown only on hover (`group-hover:block`, `peer-hover:opacity-100`) with no `group-focus`, `focus-within` or `aria-hidden` on the element (a candidate: a copy of the same content elsewhere clears it) | defect: WCAG 2.1.1, 1.4.13 | friction; broken when it is the only copy | add `group-focus-within:` and a focusable trigger, or show it always |
| UI-49 | Next.js App Router routes with no title of their own: they all show the root layout's | defect: WCAG 2.4.2 | friction | `metadata.title` or `generateMetadata` in the page, or in a `layout.tsx` beside a `"use client"` page |
| UI-50 | Hand-made `role="tablist"` or `role="radiogroup"` with no handler for the arrow keys | defect: WCAG 2.1.1, 4.1.2 | friction | native radios or the project's tabs; otherwise the pattern in `a11y.md`, Custom widgets |
| UI-51 | `draggable` with no key handler that moves it | defect: WCAG 2.5.7, 2.1.1 | friction; broken when dragging is the only way | buttons or a menu that move the item |
| UI-52 | An accessibility lint rule silenced in place (`biome-ignore lint/a11y`, `eslint-disable jsx-a11y`, `svelte-ignore a11y`) | candidate: read the code around it, and run the linter: it says when the comment no longer silences anything (`suppressions/unused` in Biome, `--report-unused-disable-directives` in ESLint) | friction once confirmed | fix what the rule points at, or a reason that holds |
| UI-53 | Two color variables of one theme under WCAG contrast: `x-foreground` on `x`, `muted-foreground`, `ring` and `input` on `background` (the kits' naming; light and dark apart) | defect: WCAG 1.4.3 for text, 1.4.11 for `ring` and `input` | broken for text and focus rings; friction for input borders | move the lightness of one of the two, then confirm on the page |
| UI-54 | A string put into the page as markup (`dangerouslySetInnerHTML`, `innerHTML`, `insertAdjacentHTML`, `v-html`, `{@html}`, `set:html`); a literal is skipped | candidate for a code review: an injection when the string can come from a user and nothing sanitizes it | none here | name where the string comes from and what escapes it, and hand it over (SKILL.md, Step 1) |
| UI-40 | A pattern this project rejected, written in DESIGN.md `### Stop using` as `` `ban: <regex>` `` (source) or `` `ban-text: <text>` `` (a UI string, any case) | owner | the severity the owner wrote, friction by default | follow the Stop using line, or move the choice to Preferences with its reason |

## Auto, needs the rendered page

See `rendered.md`: contrast, focus, overflow, tap targets, line length, type steps, nested
cards, centered body text, identical card grids, controls nested in controls, sticky that never sticks,
interrupted animations, motion timing, extreme content, input zoom and layout shift.

## Judgment

Each needs a location and a reason in the finding.

- **Palette from the brand or from a default.** Violet-on-white is the first-wave default;
  cream with terracotta and near-black with an acid accent are the second wave. Same failure,
  unless the brand's logo or manual already uses those colors: then they are the brand.
- **Hero.** Does it open with the most characteristic thing about the product, or the stock
  big number, gradient headline and pill badge?
- **One memorable move.** Boldness spent in one place, everything else quiet. Seven card
  treatments on one page is the opposite.
- **Copy.** Names the user, the job and a real number, or could sit on any SaaS page? The
  wording of labels, errors, empty states, confirmations, `alt` and headlines follows the UI
  copy register (humanize references/registers.md, UI and landing), the one list both skills
  read. Plurals
  agree ("1 member", not "1 members"; `Intl.PluralRules`), and a date older than a week is
  absolute, not "340 days ago".
- **Copy for agent.** A button that copies a brief or a report to paste in an agent: outside text in it
  (an error title, a log, a page) needs a labeled block that says it is data. Not marked: a defect,
  friction here, and a security finding for project-review when that text comes from strangers.
- **Inline handlers against the CSP.** On a site whose CSP has no `unsafe-inline`, the browser drops an
  `onclick=` even with a nonce (only `'unsafe-hashes'` lets it through), and an inline `<script>` with
  no matching nonce or hash. The control does nothing and the console says so. Broken. With no CSP, or
  when the script has its nonce, it is not a sign here.
- **Structural devices.** Numbers only on a real sequence, eyebrows only when they say
  something, dividers where space would do.
- **Three-up feature grid** of icon tile, heading and two lines, repeated; stat strips; FAQ
  accordions nobody asked for.
- **Icon tiles** (tinted rounded square behind every icon) above each heading.
- **Cards.** Icon tile, title, two lines, times six in a 3-column grid is the default every
  generator reaches for; same shape and weight, so nothing reads first. Pick by what the
  content has, and vary at least two of size, layout and treatment:
  - Real pictures (products, work, people): image-led cards with the photo doing the work.
  - A signature item: one large featured card, the rest as a compact list beside it.
  - Categories or tags: title with a colored badge or a category color, no icon.
  - Icon worth keeping: inline with the title, at text size and in text color, no tile.
  - Specifics: a price from, a count, a lead time or an example in place of the generic line.
  - Plain list: title and description with dividers when the items are just a list.
  - Cards are for choosing by eye (a photo, a look). Items compared by a number or a name
    (plans, prices, specs) go in rows or a table, where the values line up.
  - A button inside the card's link is a control nested in a control: broken. The fix keeps the
    card clickable without nesting (a stretched link with the button above it, or the button
    outside the link); `preventDefault` leaves the invalid markup in place.
  - A card image with `width`/`height` (or an `aspect-*` class) and `loading` already passes
    UI-25: never ask for another of them.
  None of these is the new pattern to repeat. Moving the icon next to the title and giving
  each card its own color already reads less generic, but six identical shapes with the same
  decoration (a circle in the corner) is still one template: something has to lead.
- **Process strips.** "How it works" in three numbered steps (icon in a tile, 01/02/03, a
  connector line, a centered title and a generic line) explains what the page could just
  do. Make it functional: put the first step's action right there (the order builder, the
  form, a button that starts it); show the real artifact instead of describing it (the
  WhatsApp message the order produces, the confirmation the client gets); and give the facts
  a buyer needs at that point (lead time, minimum order, deposit, delivery area, hours).
  Keep steps only when the order of steps is the information, and then say what each one
  takes from the user.
- **Scrolling.** The page is the main thing that scrolls. Content that does not fit wraps; a
  gallery is a carousel that still shows more is there (arrows, dots, a cut-off next item). A
  wide data table keeps two-way scroll inside a wrapper
  with `tabindex="0"`, `role="region"` and an `aria-label`, so a keyboard can scroll it; stacking
  rows as cards on a phone only works when each cell keeps its header. No second vertical
  scroller inside the page: a sidebar that runs long collapses its groups or sticks and fits,
  a panel grows with its content. A dialog, sheet or drawer body scrolls under a fixed header
  and footer, since any dialog overflows at 320px or 200% zoom. Other
  exceptions get a waiver: a chat transcript, a log or code viewer, a select's option list.
- **Typography.** On a landing, the font is the first thing that says whose page it is, and
  the defaults (UI-32) say nobody's. The brand's own face comes first; with none, choose an
  open-licensed face by what the brand is, served from the project's domain: its trade,
  its place, its era, the material it works with, the tone it talks in. Say that reason in
  one line in DESIGN.md's Typography section; "clean and modern" is not a reason. Look past
  the most popular page of the catalog, pair one display face with one text face that are
  clearly different, and check the weights you use, Spanish glyphs (accents, ñ, ¿ ¡) and
  `tabular-nums` before choosing. A serif italic for one accent word in the hero is its own
  tell. Never propose a fixed replacement list: it becomes the next default. How much it
  weighs on a landing vs an app: `surfaces.md`.
- **Centered everything**: body paragraphs over two lines centered.
- **Mock names and data** (Acme, Sarah, $123,456) shipped as real.
- **States.** Empty, loading, error and success designed, or only the happy path? An empty
  table never renders as headers over nothing: no data yet, no results for a search or
  filter, and no access each get their own state, worded per the UI copy register. Loading keeps the layout (skeleton rows), not a spinner over an empty table.
- **Actions.** A destructive action asks first in the project's modal, worded per the UI copy
  register, with the verb on a red button; undo in a toast where it can. A
  button that sends a request disables itself and shows progress until the answer, so a
  double click never creates two records. On a landing or checkout, answer the doubt that
  stops the click in a line next to the button ("you won't be charged yet", "cancel
  anytime", the delivery date), not in an FAQ further down.
- **Modals.** Close X in the top right, plus Cancel and the confirm action named by its verb;
  Esc closes, focus stays inside.
- **Errors.** Next to the field or block that failed, worded per the UI copy register, never
  one generic message above the form. The field gets `aria-invalid="true"` and `aria-describedby` pointing
  at its message, and on submit focus moves to the first field with an error.
- **Tables.** Numbers right-aligned with `tabular-nums`, one money and date format app-wide;
  long tables paginate or load as you scroll, with the header fixed; long text truncates
  with the full value reachable without a hover (the detail view, an expand, or a wrap on
  focus): a tooltip alone never shows on touch.
- **Loading.** Views load with skeletons shaped like the content, built and checked with
  the view, not added later.
- **Landing pages.** Measured scores and motion worth suggesting live in `surfaces.md`;
  whether the page can be found and quoted is the seo-review skill. An app needs neither.
- **Icons.** Icon-only buttons have a tooltip and an `aria-label`; tooltips come from one
  component, open on hover and keyboard focus, and flip or shift to stay inside the viewport.
  An icon next to its label is `aria-hidden="true"`; one icon set, no emoji. Filled and outline
  icons do not mix at the same level, and the stroke width is the same everywhere.
- **Motion by frequency.** The rule is in design-guide tokens.md (Motion); what people see a
  few times a day barely moves (color or opacity, 150ms or less). Leads to read: `onAnimationEnd`,
  `onTransitionEnd`, `AnimatePresence mode="wait"` or an `isAnimating` guard driving state.
- **Swap test.** Put a competitor's name on it. If it still fits, the screen is template.

## Not signs on their own

Bento grids, dark mode, a single gradient with a job, the font of an app's UI (surfaces.md),
weights 400 to 500 for headings. Flag them only inside a cluster or against a DESIGN.md Stop using line.

## Sources

- Card rules (UI-33, UI-34, UI-25 reserved space, nested controls, compare in rows, the doubt
  next to the button): https://iamsajid.com/ui-cards/
- Motion cost and source-level accessibility (UI-41 to UI-47), ported as checks after reading
  the MIT-licensed github.com/ibelick/skills (fixing-motion-performance, fixing-accessibility)
