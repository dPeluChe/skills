# Surfaces: landing or app

A landing sells to a stranger in seconds; an app is used by the same people every day to get
work done. The same sign weighs differently on each, and some checks only belong to one.

## Telling them apart

- **Landing**: public, indexable pages that present a product, a person or an offer: home,
  pricing, services, a proposal or demo landing, a blog post.
- **App**: behind a login or for a known team: dashboards, admin panels, settings, internal
  flows (checkout steps, onboarding wizards, back-office forms).
- One repo often has both (an Astro or Next marketing route group next to `/dashboard`).

## What changes by surface

| Topic | Landing | App, dashboard, internal flow |
|---|---|---|
| Font (UI-32) | polish, part of the Style verdict: the face carries the brand | not a sign: Inter or the system stack is fine; drop UI-32 hits here |
| Motion | suggested: one signature moment, below | only in answer to an action; nothing enters on load or scroll |
| Lighthouse, react-doctor | measured, below | not a gate; measure a slow screen only when asked |
| SEO and AI search | the seo-review skill (`flowkit seo-scan` on the build) | `noindex` on anything behind a login; no SEO work, no `llms.txt` |
| Density | generous spacing, one idea per section | dense: zebra tables, pagination, sticky headers, filters that persist |
| States (UI-23, UI-24, skeletons) | rare: a form's success and error; a table on a landing is a picture of one, so UI-23 and UI-24 there go to Dropped (or mark it `aria-hidden`) | required on every data view |
| Cards and strips (UI-28, UI-29) | polish, part of a cluster | stat cards are fine when each shows a real number |
| Copy | specifics a buyer needs, run through humanize | labels and verbs; no marketing tone inside the product |

## Landing: measured scores

Run on the deployed URL when there is one: a local server has no network latency, so
performance reads high and is only a proxy (say so in the report). Without a deploy, use the
built site, not the dev server. Mobile and desktop, median of three runs. Use the repo's own
scripts when they exist (`npm run audit`, `npm run doctor`, a Lighthouse wrapper): their
budgets win over the targets here. Downloads follow SKILL.md Step 2; with a local install,
drop `npx --yes` and the version.

- Lighthouse: `npx --yes lighthouse@13.6.0 <url> --form-factor=mobile --quiet --chrome-flags="--headless=new" --output=json`.
  For desktop, replace `--form-factor=mobile` with `--preset=desktop`: the form factor alone
  keeps the phone screen and throttling, and desktop performance reads falsely low.
  Targets: performance 80 or more on mobile (90 on desktop); accessibility, best practices and
  SEO 90 or more. Under target is friction; under 50 in any category is broken. Report each
  failing audit by its Lighthouse id with the element it names.
- react-doctor, only when `package.json` has `react`: `npx --yes react-doctor@0.9.23 . --verbose`.
  Under 90 is friction; report its rule ids next to ours.
- A score that could not run (no build, no Chrome) goes under "Not verified", never as a pass.

## Landing: motion worth suggesting

Motion is optional: suggest it only where it has a job, at most one or two moves per page,
chosen from what the page has:

- A hero that assembles once: secondary pieces enter in one short sequence (under 600 ms
  total), then stay still. The largest element (the LCP: headline or product shot) is painted
  from the first frame, never from `opacity: 0`, or the entrance delays LCP.
- A section that answers the scroll with meaning: a number counting up to a real figure (the
  final value is in the HTML, so no-JS, screen readers and reduced motion get it), a before
  and after that slides, a timeline that fills as you pass it.
- Direct feedback on what the visitor touches: a card that lifts on hover and on
  `:focus-visible` alike, a button that presses, a form field that confirms as it validates.
- Transitions between states of the same thing (a pricing toggle, a tab) instead of a cut.

Always transform and opacity only (UI-13), `prefers-reduced-motion` respected (UI-20), no idle
loops (UI-14), and never the same fade-up on every section: that is its own tell. A stagger
steps 30 to 80ms, uneven, and never blocks a click while it plays.

## App: what a dashboard or internal flow needs instead

The States, Actions, Modals, Errors, Tables and Loading entries in `signs.md` apply in full.
On top of them:

- Speed over show: optimistic updates, no entrance animation on data.
- Forms: five fields or fewer fit a modal; more is a page.
- Keyboard: every action reachable, shortcuts for repeated work.
- Navigation that keeps the user's place: filters and pagination in the URL, back returns to
  the same scroll and selection.

## Long pages: one view showing everything

Read it from the source, or from the screenshot already taken; never scroll a browser to
measure it. A block is a heading-led section, a card group, a table, a form or a chart; a long
form counts each of its titled sections or fieldsets. Repeats of one kind (a feed, rows of one
table) are one block: that is pagination, not this rule. Header, nav and footer do not count.
An article, a blog post or a docs page is exempt: long reading in sequence is its form.

1. Count the blocks the view renders in one scroll, following the components it imports.
2. Look for a split already there: tabs, a sub menu or side nav, child routes, an anchor nav
   that stays visible, sections collapsed by default. It settles the row when what still shows
   at once, outside the split, is under the threshold.
3. No split and over the threshold below: a friction row (`J-long-<route-slug>`) that names
   the blocks and proposes the groups by what the user comes to do.

- **App**: 8 or more blocks read one after another (a settings page, a long form, a detail
  view). Propose tabs or child routes, each with its own URL so back and a shared link land on
  the same group; a form or settings page may use section anchors instead. An overview read at
  a glance (stat cards, a chart, recent activity) is exempt: tabs would hide it.
- **Landing**: one long scroll is the form. Flag it at 15 or more marketing sections. Propose cutting,
  merging or moving detail to a child page (pricing, a case study), not tabs that hide the
  offer.
