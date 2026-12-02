#!/usr/bin/env bash
# A small app with real tokens in globals.css (one accent, graphite neutrals), a brand doc with
# one ban and one sanctioned exception, and one raw hex outside the tokens.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src/app src/components docs/GUIDES
printf '{ "name": "tally", "version": "0.2.0", "dependencies": { "next": "16.0.0", "react": "19.0.0" } }\n' > package.json
cat > src/app/globals.css <<'CSS'
:root {
  --color-page: oklch(0.975 0.003 260);
  --color-card: oklch(0.995 0.002 260);
  --color-text: oklch(0.22 0.004 260);
  --color-text-muted: oklch(0.52 0.004 260);
  --color-accent: oklch(0.62 0.15 150);
  --color-danger: oklch(0.55 0.18 28);
  --font-sans: "IBM Plex Sans", system-ui, sans-serif;
  --font-mono: "IBM Plex Mono", ui-monospace, monospace;
  --radius-sm: 6px;
  --radius-md: 10px;
  --space-1: 4px;
  --space-2: 8px;
  --space-4: 16px;
  --space-6: 24px;
}
body { background: var(--color-page); color: var(--color-text); font: 15px/1.5 var(--font-sans); }
h1 { font-size: 32px; line-height: 1.15; font-weight: 600; }
.num { font-family: var(--font-mono); font-variant-numeric: tabular-nums; }
.hero { background: linear-gradient(120deg, var(--color-accent), oklch(0.7 0.12 180)); }
CSS
cat > src/components/Button.tsx <<'TSX'
export function Button({ children }: { children: React.ReactNode }) {
  return <button style={{ background: "var(--color-accent)", color: "var(--color-card)", borderRadius: "var(--radius-md)", padding: "8px 16px" }}>{children}</button>;
}
TSX
cat > src/components/Card.tsx <<'TSX'
export function Card({ children }: { children: React.ReactNode }) {
  return <div style={{ background: "var(--color-card)", borderRadius: "var(--radius-md)", borderLeft: "3px solid #7c3aed" }}>{children}</div>;
}
TSX
cat > docs/GUIDES/BRAND.md <<'MD'
# Tally brand notes

Tally is a shared expense tracker for small farm cooperatives.

- Never use gradient text, anywhere.
- The hero keeps its green-to-teal gradient: it is the field-at-dawn image from the logo.
- Numbers always in IBM Plex Mono with tabular figures.
MD
g add -A; g commit -qm "init"
