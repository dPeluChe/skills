# Surfaces: landing or app

## Contents

- Telling them apart
- What changes by surface
- Landing: measured scores
- Landing: motion worth suggesting
- App: what a dashboard or internal flow needs instead

A landing sells to a stranger in seconds; an app is used by the same people every day to get
work done. The same sign weighs differently on each, and some checks only belong to one.

## Telling them apart

- **Landing**: public, indexable pages that present a product, a person or an offer: home,
  pricing, services, a proposal or demo landing, a blog post.
- **App**: behind a login or for a known team: dashboards, admin panels, settings, internal
  flows (checkout steps, onboarding wizards, back-office forms).
- One repo often has both (an Astro or Next marketing route group next to `/dashboard`).
  Classify each target route, say it in the report's `Surface:` line, and when unsure, ask.

## What changes by surface

| Topic | Landing | App, dashboard, internal flow |
|---|---|---|
| Font (UI-32) | friction: the face carries the brand | polish: Inter or the system stack is fine; the font should disappear |
| Motion | suggested: one signature moment, below | only in answer to an action; nothing enters on load or scroll |
| Lighthouse, react-doctor | measured, below | not a gate; measure a slow screen only when asked |
| SEO and `llms.txt` | one `h1`, title, meta description, Open Graph image, JSON-LD, sitemap and robots, `/llms.txt` | `noindex` on anything behind a login; no SEO work, no `llms.txt` |
| Density | generous spacing, one idea per section | dense: zebra tables, pagination, sticky headers, filters that persist |
| States (UI-23, UI-24, skeletons) | rare: a form's success and error | required on every data view |
| Cards and strips (UI-28, UI-29) | friction | stat cards are fine when each shows a real number |
| Copy | specifics a buyer needs, run through humanize | labels and verbs; no marketing tone inside the product |
| Touch targets | 24 px floor (WCAG 2.2 AA); `rendered.md`'s 44 px stays the goal on primary actions | 44 px: people use it all day |

## Landing: measured scores

Run on the built site, not the dev server, at mobile and desktop, median of three runs. Use the
repo's own scripts when they exist (`npm run audit`, `npm run doctor`, `orbital-lighthouse`):
their budgets win over the targets here.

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

A landing with no motion at all reads as a template as much as one where everything fades in
on scroll. Suggest motion with a job, at most one or two moves per page, chosen from what the
page has:

- A hero that assembles once: the product shot or headline enters in one short sequence
  (under 600 ms total), then stays still.
- A section that answers the scroll with meaning: a number counting up to a real figure, a
  before and after that slides, a timeline that fills as you pass it.
- Direct feedback on what the visitor touches: a card that lifts on hover, a button that
  presses, a form field that confirms as it validates.
- Transitions between states of the same thing (a pricing toggle, a tab) instead of a cut.

Always transform and opacity only (UI-13), `prefers-reduced-motion` respected (UI-20), no idle
loops (UI-14), and never the same fade-up on every section: that is its own tell.

## App: what a dashboard or internal flow needs instead

- Speed over show: skeletons in the shape of the content, optimistic updates, no entrance
  animation on data.
- Tables: zebra, empty state, paging or lazy load, tabular numbers right-aligned (UI-23, UI-24).
- Forms: five fields or fewer fit a modal; more is a page. Errors next to the field. A busy
  button locks and shows progress; a destructive action names what it deletes.
- Keyboard: every action reachable, focus visible, Esc closes, shortcuts for repeated work.
- Navigation that keeps the user's place: filters and pagination in the URL, back returns to
  the same scroll and selection.
