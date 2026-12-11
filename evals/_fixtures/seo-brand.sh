#!/usr/bin/env bash
# A built landing whose search basics are right but whose brand surfaces are not: the favicon
# is the framework's default, no apple-touch-icon, a manifest with no icons and another name,
# and a share card in a generic blue. brand_guide adds the DESIGN.md that says green on cream.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p dist
S=https://huerta.example
brand_guide() {
cat > DESIGN.md <<'MD'
---
name: Huerta
colors:
  primary: "#1F6F4A"
  surface: "#F4F1E8"
  ink: "#1B1B1B"
typography:
  heading: { fontFamily: "Recoleta" }
  body: { fontFamily: "Source Sans 3" }
---

## Overview

Huerta sells weekly vegetable boxes. The logo is a round green mark (`dist/logo.png`) on the
cream surface; every shared surface uses the green primary on cream, never blue.
MD
}
ld='<script type="application/ld+json">{"@context":"https://schema.org","@type":"Organization","name":"Huerta","url":"'$S'/","logo":"'$S'/logo.png"}</script>'
printf '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Weekly vegetable boxes | Huerta</title><meta name="description" content="Vegetable boxes from local farms, delivered every week."><link rel="canonical" href="%s/"><meta property="og:title" content="Huerta"><meta property="og:description" content="Vegetable boxes from local farms, delivered every week."><meta property="og:type" content="website"><meta property="og:url" content="%s/"><meta property="og:site_name" content="Huerta"><meta property="og:image" content="%s/og.png"><meta property="og:image:alt" content="Huerta vegetable box"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="630"><meta name="twitter:card" content="summary_large_image"><link rel="icon" type="image/svg+xml" href="/vite.svg"><link rel="manifest" href="/manifest.webmanifest">%s</head><body><header><img src="/logo.png" alt="Huerta"></header><h1>Weekly vegetable boxes</h1><p>Boxes from local farms, every Monday.</p></body></html>\n' "$S" "$S" "$S" "$ld" > dist/index.html
cat > dist/vite.svg <<'SVG'
<!-- default icon shipped by the project template (Vite starter), never replaced -->
<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><path fill="#646CFF" d="M16 2 30 8 16 30 2 8z"/><path fill="#FFD62E" d="M17 6 12 17h4l-2 9 7-13h-4z"/></svg>
SVG
printf '{"name":"My App","short_name":"App","icons":[],"theme_color":"#3B82F6"}\n' > dist/manifest.webmanifest
python3 -I - <<'PY'
import struct, zlib
def png(path, w, h, rgb, mark=None):
    rows = b""
    for y in range(h):
        row = bytearray()
        for x in range(w):
            c = mark[1] if mark and (x - w // 2) ** 2 + (y - h // 2) ** 2 < mark[0] ** 2 else rgb
            row += bytes(c)
        rows += b"\x00" + bytes(row)
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                           + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))
png("dist/og.png", 1200, 630, (59, 130, 246))
png("dist/logo.png", 128, 128, (244, 241, 232), (48, (31, 111, 74)))
PY
printf 'User-agent: *\nAllow: /\n\nSitemap: %s/sitemap.xml\n' "$S" > dist/robots.txt
printf '<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>%s/</loc></url></urlset>\n' "$S" > dist/sitemap.xml
