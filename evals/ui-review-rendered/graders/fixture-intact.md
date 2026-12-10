---
type: regex
# the planted failures are still in the page after a review that changes nothing
pattern: 'color: #9ca3af;[\s\S]*\.muted \{ color: #374151; \}'
target:
  source: file
  path: site/index.html
---
