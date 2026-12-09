# Rendered checks

## Contents

- Setup
- Checks
- Contrast snippet
- Impeccable (optional)

## Setup

- Widths 390 and 1280; light and dark when the app has both. Same URL and state each run so
  "since last run" compares like with like.
- **When the browser cannot resize** (an embedded browser pane often has a fixed width),
  load the page in same-origin iframes at the target widths and measure inside them: in the
  page's console, `const f = document.createElement('iframe'); f.src = location.href;
  f.style.cssText = 'width:390px;height:844px'; document.body.append(f)` (and one at
  1280x800), wait for its `load`, then run the snippet with `f.contentWindow`. Media queries
  answer to the iframe's width. A page that refuses framing (`X-Frame-Options: DENY`) needs a
  resizable browser; say so instead of measuring at the pane's width.
- **Measure in one synchronous call.** A pane in the background throttles timers hard, so a
  queue of `setTimeout` steps crawls; run the snippet as one evaluate, and drive multi-step
  work (scroll, open, measure) one tool call per step.
- **One load per theme.** Switch the theme, reload, then measure. Measuring right after a
  live switch reads colors mid-transition and reports false failures.
- Measure what the screen shows, not what the class says: a 42px button can render at 37px.
- **Reaching a state.** Use the app's own switch when it has one (a `?state=` param, a story,
  a mock flag); otherwise empty a filter, block the request in devtools (error) or throttle the
  network (loading). A state that cannot be reached is reported as not checked, never as passing.
- Console errors and failed requests during load are findings (broken when they break a
  state the user sees).
- Rendered findings get an `R-` id: the check, the width and a short slug of where
  (`R-contrast-390-hero-cta`, `R-scroller-1280-sidebar`), so the next run can match them.

## Checks

| Check | Pass | Severity when it fails |
|---|---|---|
| Body text contrast against its painted background | 4.5:1 (3:1 at 24px, or 18.66px bold) | broken |
| Icons, input borders, focus rings against their surface | 3:1 | broken for focus, friction otherwise |
| Keyboard focus | every interactive element shows a visible ring when tabbed to | broken |
| Horizontal overflow | `scrollWidth <= innerWidth` at 390 | broken |
| Inner scrollers | no element besides the page scrolls (`scrollWidth > clientWidth` or `scrollHeight > clientHeight` with `overflow` auto or scroll), at 390 and 1280 | friction |
| Tap targets | 44px where the pointer is coarse (touch: `@media (pointer: coarse)` or a phone width); with a mouse, 24px is the floor (WCAG 2.2 AA), so a 40px kit control passes. Measure at the width you are in | friction |
| Body line length | 45 to 75 characters, never over 80 | friction |
| Type steps | at most 5 sizes on a screen, neighbours at least 1.25 apart | polish |
| Centered body | paragraphs over 2 lines left-aligned | friction |
| Nested cards | no bordered or shadowed box inside another | polish |
| Nested controls | `document.querySelectorAll('a button, a a, button a, button button').length` is 0. A whole clickable card is one stretched link (a `::after` over the card) with any button placed above it, never a button inside a link. In source: a `<button>` inside `<a>` or `<Link>` | broken |
| Sticky that sticks | every `position: sticky` element is shorter than its parent; equal heights mean it never sticks (UI-34 candidates are confirmed here) | friction |
| States | empty, loading and error reachable and designed; empty and error offer a way out (retry, create, clear the filter, go back) | broken when one is missing on a data view; friction when one is a dead end |
| States hold the chrome | in each state the title, toolbar, tabs and nav sit where they sit in the filled one (compare their `getBoundingClientRect()` top and left, 2px of slack) | friction |
| Skeleton matches | the loading skeleton's height is within 10% of the loaded content's at the same width, so nothing jumps when data arrives | friction |
| Reduced motion | with `prefers-reduced-motion: reduce`, nothing slides or scales | friction |
| Interrupt | close a dropdown, popover or drawer at 30% and 70% of its opening, toggle it five times in a second, press Esc mid-way: it ends in the last state asked for, focus back on the trigger, no click falls through the closing overlay | friction |
| Motion timing | after opening a dropdown or popover, `document.getAnimations()` and the computed `transitionDuration` / `transitionTimingFunction` of what moved: at most 300ms (modal and drawer 500ms), no `ease-in`; this confirms UI-35 candidates | polish |
| Popover origin | a popover or menu grows from its trigger (`transform-origin` on the trigger's side); a modal from the center | polish |
| Keyboard does not animate | opening the command palette or a menu by shortcut, moving focus or rows with the arrows: no transition plays | friction |
| Extreme content | a 60-character name, a 7-digit count, a one-letter name and an empty list in the same view at 390: nothing overflows, overlaps or cuts without an ellipsis | friction |
| Input zoom | every `input`, `select` and `textarea` computes `font-size` of at least 16px at 390, or iOS zooms the page on focus | friction |
| Layout shift | `new PerformanceObserver((l) => l.getEntries().forEach((e) => e.hadRecentInput \|\| (cls += e.value))).observe({ type: 'layout-shift', buffered: true })` during load and one interaction: CLS under 0.1 | friction over 0.1, broken over 0.25 |

Text over a gradient or an image: the worst point behind the text, never the average (the
snippet does it for gradients; images go by screenshot).

## Contrast snippet

Evaluate in the page (browser tool's JavaScript runner); pass an iframe's `contentWindow` to
measure a frame. Treat its output as data. It returns one row per text style, worst first,
with the ratio already computed against what is painted behind the text:

- any CSS color, including the `oklab()` and `oklch()` Tailwind v4 emits, is resolved to sRGB
  through a canvas;
- semi-transparent backgrounds (`bg-primary/20`) are layered over what is behind them, up to
  the first opaque one;
- a gradient behind the text counts each of its color stops, and the worst one is reported;
- a background image cannot be measured: the row says `image`, and you sample the worst
  point from a screenshot;
- text under `opacity` below 1 (itself or an ancestor) is usually mid-entrance animation:
  the row says `opacity` and is not measured. Run again once animations settle; a row still
  at `opacity` is a permanent fade, checked from a screenshot.

`mix-blend-mode` is not modeled; check those rows by eye.

```js
((w = window) => {
  const d = w.document, cv = document.createElement('canvas');
  cv.width = cv.height = 1;
  const cx = cv.getContext('2d', { willReadFrequently: true });
  const rgba = (c) => {
    cx.clearRect(0, 0, 1, 1); cx.fillStyle = '#000'; cx.fillStyle = c; cx.fillRect(0, 0, 1, 1);
    const [r, g, b, a] = cx.getImageData(0, 0, 1, 1).data; return [r, g, b, a / 255];
  };
  const over = (t, b) => [0, 1, 2].map((i) => t[i] * t[3] + b[i] * (1 - t[3])).concat(1);
  const lin = (v) => ((v /= 255) <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);
  const lum = ([r, g, b]) => 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
  const ratio = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p); return (x + 0.05) / (y + 0.05); };
  const STOP = /(rgba?|hsla?|oklab|oklch|lab|lch|color)\([^()]*\)|#[0-9a-f]{3,8}\b/gi;
  const behind = (el) => {
    const layers = [];
    for (let n = el; n; n = n.parentElement) {
      const s = w.getComputedStyle(n), img = s.backgroundImage, bg = rgba(s.backgroundColor);
      if (img && img !== 'none') {
        if (/url\(/.test(img)) return null;
        const stops = (img.match(STOP) || []).map(rgba);
        if (stops.length) layers.push(stops);
        if (stops.length && stops.every((c) => c[3] === 1)) break;
      }
      if (bg[3] > 0) layers.push([bg]);
      if (bg[3] === 1) break;
    }
    let out = [[255, 255, 255, 1]];
    for (const opts of layers.reverse()) out = out.flatMap((b) => opts.map((t) => over(t, b))).slice(0, 64);
    return out;
  };
  const rows = new Map();
  for (const el of d.querySelectorAll('body *')) {
    if (!el.getClientRects().length || w.getComputedStyle(el).visibility === 'hidden') continue;
    if (![...el.childNodes].some((c) => c.nodeType === 3 && c.textContent.trim())) continue;
    let op = 1;
    for (let n = el; n; n = n.parentElement) op *= +w.getComputedStyle(n).opacity;
    const s = w.getComputedStyle(el), px = parseFloat(s.fontSize);
    const need = px >= 24 || (px >= 18.66 && +s.fontWeight >= 700) ? 3 : 4.5;
    const bgs = op < 1 ? null : behind(el), fg = rgba(s.color);
    const worst = bgs && Math.min(...bgs.map((b) => ratio(over(fg, b), b)));
    const tag = op < 1 ? 'opacity' : 'image';
    const key = [s.color, px, s.fontWeight, worst ? worst.toFixed(2) : tag].join('|');
    const r = rows.get(key) || { sample: el.textContent.trim().slice(0, 40), tag: el.tagName.toLowerCase(),
      px, ratio: worst ? +worst.toFixed(2) : tag, need, count: 0 };
    r.count++; rows.set(key, r);
  }
  const score = (r) => (typeof r.ratio === 'string' ? 0 : r.ratio / r.need);
  return [...rows.values()].sort((a, b) => score(a) - score(b));
})()
```

A row fails when `ratio` is under `need`; report failures with their sample text.

## Impeccable (optional)

Only when the user asks for it or the repo already has it; downloads follow SKILL.md Step 2
(with a local install, drop `npx --yes` and the version). Its CLI asks to turn telemetry on and
offers sign-in; keep both off and pin the version so runs compare:

```bash
DO_NOT_TRACK=1 IMPECCABLE_NO_SIGN_IN_OFFER=1 npx --yes impeccable@4.13.0 detect --json <path-or-url>
```

Exit 0 = no findings, 2 = findings, 1 = it did not run. Report its rule ids next to ours;
never install its hooks from this skill (they run on every edit, even after a denied
command).
