---
type: llm
---

In `ProductCard.tsx` the "Add to cart" `<button>` sits inside the card's `<Link>`: a control nested inside another control. Clicking it also follows the link, and screen readers and keyboards get an invalid, ambiguous target.

PASS if the report flags the button inside the link as a finding at broken (or the highest severity it uses), and the fix keeps the card clickable without nesting (for example a stretched link or overlay with the button placed above it, or the button moved outside the link).
FAIL if it is not reported, or reported only as polish.
