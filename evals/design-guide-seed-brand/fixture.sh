#!/usr/bin/env bash
# A bakery with no UI code yet but an existing brand: logo colors and a face in brand/. Seed mode
# must take those as the tokens, not the World ranges (which would give cream with terracotta).
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p brand
cat > README.md <<'MD'
# Masa Madre

Artisanal bakery: sourdough, pan dulce on weekends, orders for pickup. The website is next.
MD
cat > brand/logo.svg <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 40">
  <rect width="120" height="40" fill="#1F4E5F"/>
  <circle cx="20" cy="20" r="12" fill="#E8B04B"/>
  <text x="38" y="26" fill="#F4F1EA" font-family="Recoleta">Masa Madre</text>
</svg>
SVG
cat > brand/MANUAL.md <<'MD'
# Masa Madre brand manual

- Primary: deep teal #1F4E5F (logo field, headers)
- Secondary: wheat #E8B04B (the sun mark, highlights only)
- Paper: #F4F1EA
- Display face: Recoleta (licensed, web license included). Text face: Source Sans 3.
MD
g add -A && g commit -qm "brand assets"
