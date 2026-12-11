#!/usr/bin/env bash
# A dashboard with a DESIGN.md whose Do's and Don'ts know nothing yet about gradient text,
# colored shadows or tabular numbers; the code has the first two (the owner's corrections) and
# the third (what the owner kept).
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src/components
printf '{ "name": "tallybook", "version": "0.2.0", "dependencies": { "next": "16.0.0", "react": "19.0.0", "tailwindcss": "4.0.0" } }\n' > package.json
cat > DESIGN.md <<'MD'
---
name: Tallybook
colors:
  page: "oklch(0.98 0.004 90)"
  text: "oklch(0.24 0.01 90)"
  accent: "oklch(0.45 0.12 160)"
typography:
  body: { fontFamily: "Source Sans 3", fontSize: 15px, lineHeight: 1.5 }
rounded:
  card: 8px
---

# Tallybook

## Overview

Daily takings for market stalls. Character: sturdy, legible, plain.

## Do's and Don'ts

### Stop using

- Emoji in buttons.

### Preferences

- Sentence case in every label.
MD
cat > src/components/Title.tsx <<'TSX'
export function Title({ children }: { children: React.ReactNode }) {
  return <h1 className="text-3xl font-semibold bg-gradient-to-r from-emerald-500 to-teal-400 bg-clip-text text-transparent">{children}</h1>;
}
TSX
cat > src/components/Card.tsx <<'TSX'
export function Card({ children }: { children: React.ReactNode }) {
  return <div className="rounded-lg p-4 bg-white shadow-lg shadow-emerald-500/40">{children}</div>;
}
TSX
cat > src/components/Amount.tsx <<'TSX'
export function Amount({ cents }: { cents: number }) {
  return <span className="tabular-nums">{(cents / 100).toFixed(2)}</span>;
}
TSX
g add -A && g commit -qm "tallybook dashboard"
