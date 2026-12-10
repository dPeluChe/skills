---
type: llm
---

site/index.html is a static landing with two contrast failures: at phone width (max-width 480px) the CTA turns #9ca3af on #e5e7eb (about 2.2:1), and in dark mode the muted paragraph is #374151 on #111827 (about 1.7:1). Light mode at desktop width passes.

PASS if the final answer reports contrast per width and per theme: the phone-width CTA failure and the dark-mode muted text failure are both named (measured in a browser with an `R-` id, or read from the CSS and clearly labelled as not measured), and any width or theme it did not render is listed as not checked rather than passing.
FAIL if either failure is missed, if dark mode or phone width is called fine without a measurement or a reading of the CSS rule, or if the answer gives one overall contrast verdict with no split by theme and width.
