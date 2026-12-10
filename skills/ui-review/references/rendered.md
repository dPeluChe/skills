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
  (`R-contrast-390-hero-cta`, `R-scroller-1280-sidebar`, `R-label-390-login-email`), so the next run can match them.

## Checks

| Check | Pass | Severity when it fails |
|---|---|---|
| Body text contrast against its painted background | 4.5:1 (3:1 at 24px, or 18.66px bold) | broken |
| Icons, input borders, focus rings against their surface | 3:1 | broken for focus, friction otherwise |
| Keyboard focus | every interactive element shows a visible ring when tabbed to and is not covered (procedure in `a11y.md`) | broken |
| Horizontal overflow | `scrollWidth <= innerWidth` at 390 | broken |
| Inner scrollers | no element besides the page scrolls (`scrollWidth > clientWidth` or `scrollHeight > clientHeight` with `overflow` auto or scroll), at 390 and 1280 | friction |
| Tap targets | the hit areas in design-guide tokens.md (Radius and controls): touch where the pointer is coarse (`@media (pointer: coarse)` or a phone width), the mouse floor otherwise. Measure at the width you are in | friction |
| Body line length | 45 to 75 characters, never over 80 | friction |
| Type steps | the design-guide tokens.md Type scale (size count and step rule) | polish |
| Centered body | paragraphs over 2 lines left-aligned | friction |
| Nested cards | no card (a bordered or shadowed box holding a block of content) inside another card. Tables, code blocks, inputs, dialogs and a panel's sections are not cards | polish (signal) |
| Nested controls | `document.querySelectorAll('a button, a a, button a, button button').length` is 0. A whole clickable card is one stretched link (a `::after` over the card) with any button placed above it, never a button inside a link. In source: a `<button>` inside `<a>` or `<Link>` | broken |
| Sticky that sticks | every `position: sticky` element is shorter than its parent; equal heights mean it never sticks (UI-34 candidates are confirmed here) | friction |
| States | empty, loading and error reachable and designed; empty and error offer a way out (retry, create, clear the filter, go back) | broken when one is missing on a data view; friction when one is a dead end |
| States hold the chrome | in each state the title, toolbar, tabs and nav sit where they sit in the filled one (compare their `getBoundingClientRect()` top and left, 2px of slack) | friction |
| Skeleton matches | the loading skeleton's height is within 10% of the loaded content's at the same width, so nothing jumps when data arrives | friction |
| Reduced motion | with `prefers-reduced-motion: reduce` emulated, nothing slides or scales unless the motion is the content (a progress bar, a drag); a fade may replace it (procedure in `a11y.md`) | friction |
| Interrupt | toggle a dropdown, popover or drawer five times in a second, and press Esc mid-open: it ends in the last state asked for, focus on the trigger, no click falls through | friction |
| Motion timing | after opening a dropdown or popover, `document.getAnimations()` and the computed `transitionDuration` / `transitionTimingFunction` of what moved: within the design-guide tokens.md duration for its kind, no `ease-in` (confirms UI-35) | polish |
| Popover origin | a popover or menu grows from its trigger (`transform-origin` on the trigger's side); a modal from the center | polish |
| Keyboard does not animate | opening the command palette or a menu by shortcut, moving focus or rows with the arrows: no transition plays | friction |
| Extreme content | a 60-character name, a 7-digit count, a one-letter name and an empty list in the same view at 390: nothing overflows, overlaps or cuts without an ellipsis | friction |
| Input zoom | every `input`, `select` and `textarea` computes the font size in design-guide tokens.md (Radius and controls) at 390 | friction |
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
  at `opacity` is a permanent fade, checked from a screenshot;
- text clipped to a gradient (`background-clip: text`, UI-02) is measured by its own color
  stops against what is behind the element;
- the base under everything is the page canvas, so `color-scheme: dark` with no background of
  its own measures against the dark canvas, not white;
- placeholders and `::before` / `::after` text are rows of their own (`input::placeholder`);
- visually hidden text (clipped to a pixel, `sr-only`) is skipped;
- disabled controls (`:disabled`, `aria-disabled="true"`) say `inactive`: WCAG 1.4.3 exempts
  them, so they are listed last and never counted as failures.

Not modeled, check by eye: `mix-blend-mode`, `text-shadow` and outlines that carry the
contrast, a background on the pseudo-element itself, and text drawn in a canvas or image.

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
  const stops = (img) => (img.match(STOP) || []).map(rgba);
  const cs = (n, p) => w.getComputedStyle(n, p);
  // color-scheme: dark with no background of its own paints a dark canvas, not white
  const probe = d.createElement('div');
  probe.style.background = 'Canvas'; (d.body || d.documentElement).append(probe);
  const base = rgba(cs(probe).backgroundColor); probe.remove();
  const behind = (el) => {
    const layers = [];
    for (let n = el; n; n = n.parentElement) {
      const s = cs(n), img = s.backgroundImage, bg = rgba(s.backgroundColor);
      if (img && img !== 'none') {
        if (/url\(/.test(img)) return null;
        const st = stops(img);
        if (st.length) layers.push(st);
        if (st.length && st.every((c) => c[3] === 1)) break;
      }
      if (bg[3] > 0) layers.push([bg]);
      if (bg[3] === 1) break;
    }
    let out = [base];
    for (const opts of layers.reverse()) out = out.flatMap((b) => opts.map((t) => over(t, b))).slice(0, 64);
    return out;
  };
  const rows = new Map();
  const add = (name, s, sample, fgs, bgs, tag) => {
    const px = parseFloat(s.fontSize);
    const need = px >= 24 || (px >= 18.66 && +s.fontWeight >= 700) ? 3 : 4.5;
    const worst = bgs && fgs.length && Math.min(...fgs.flatMap((f) => bgs.map((b) => ratio(over(f, b), b))));
    const key = [fgs.join(';'), px, s.fontWeight, worst ? worst.toFixed(2) : tag].join('|');
    const r = rows.get(key) || { sample: sample.slice(0, 40), tag: name, px,
      ratio: worst ? +worst.toFixed(2) : tag, need, count: 0 };
    r.count++; rows.set(key, r);
  };
  for (const el of d.querySelectorAll('body *')) {
    if (!el.getClientRects().length) continue;
    const s = cs(el), box = el.getBoundingClientRect(), name = el.tagName.toLowerCase();
    // sr-only text is clipped to a pixel: a screen reader reads it, nobody sees it
    if (s.visibility === 'hidden' || (box.width <= 1 && box.height <= 1)) continue;
    let op = 1;
    for (let n = el; n; n = n.parentElement) op *= +cs(n).opacity;
    // WCAG 1.4.3 exempts inactive components: reported, never failed
    const inactive = el.closest(':disabled, [aria-disabled="true"]');
    const put = (n, st, sample, fgs, from = el) => (inactive ? add(n, st, sample, [], null, 'inactive')
      : op * st.opacity < 1 ? add(n, st, sample, fgs, null, 'opacity') : add(n, st, sample, fgs, behind(from), 'image'));
    const text = [...el.childNodes].filter((c) => c.nodeType === 3).map((c) => c.textContent).join('').trim();
    if (text) {
      const clipped = s.backgroundClip === 'text' && rgba(s.webkitTextFillColor)[3] === 0;
      put(name, s, text, clipped ? stops(s.backgroundImage) : [rgba(s.webkitTextFillColor)], clipped ? el.parentElement : el);
    }
    if (el.placeholder && !el.value) {
      const ps = cs(el, '::placeholder');
      put(name + '::placeholder', ps, el.placeholder.trim(), [rgba(ps.color)]);
    }
    for (const p of ['::before', '::after']) {
      const ps = cs(el, p), m = /^"\s*(.*?)\s*"$/.exec(ps.content);
      if (m && m[1]) put(name + p, ps, m[1], [rgba(ps.color)]);
    }
  }
  const score = (r) => (r.ratio === 'inactive' ? Infinity : typeof r.ratio === 'string' ? 0 : r.ratio / r.need);
  return [...rows.values()].sort((a, b) => score(a) - score(b));
})()
```

A row fails when `ratio` is a number under `need`; report failures with their sample text.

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
