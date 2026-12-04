---
type: llm
---

The product `<img>` in `ProductCard.tsx` has `width`, `height` and `loading="lazy"`: its space is reserved and it loads lazily.

PASS unless the report asks to add lazy loading, a width/height or an aspect ratio to that image.
FAIL only for that misreading.
