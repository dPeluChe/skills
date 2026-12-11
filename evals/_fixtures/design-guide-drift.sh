#!/usr/bin/env bash
# An app with a DESIGN.md that has drifted from the code: the accent and the card radius changed
# in globals.css, a warning color the guide lists is used nowhere, and a raw hex sits in a component.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src/app src/components
printf '{ "name": "ledgerly", "version": "0.3.0", "dependencies": { "next": "16.0.0", "react": "19.0.0" } }\n' > package.json
cat > DESIGN.md <<'MD'
---
name: Ledgerly
colors:
  page: "oklch(0.975 0.003 260)"
  text: "oklch(0.22 0.004 260)"
  accent: "oklch(0.62 0.15 150)"
  warning: "oklch(0.8 0.15 85)"
typography:
  body: { fontFamily: "IBM Plex Sans", fontSize: 15px, lineHeight: 1.5 }
rounded:
  card: 10px
components:
  button-primary: { backgroundColor: "{colors.accent}", textColor: "{colors.page}", rounded: "{rounded.card}" }
---

# Ledgerly

## Overview

Bookkeeping for small workshops. Character: plain, exact, quiet. Keep this line: hand-checked by the owner.

## Do's and Don'ts

### Stop using

- Gradient text.

### Preferences

- Tabular numbers in every amount.
MD
cat > src/app/globals.css <<'CSS'
:root {
  --color-page: oklch(0.975 0.003 260);
  --color-text: oklch(0.22 0.004 260);
  --color-accent: oklch(0.58 0.19 25);
  --font-sans: "IBM Plex Sans", system-ui, sans-serif;
  --radius-card: 14px;
}
body { background: var(--color-page); color: var(--color-text); font: 15px/1.5 var(--font-sans); }
CSS
cat > src/components/Button.tsx <<'TSX'
export function Button({ children }: { children: React.ReactNode }) {
  return <button style={{ background: "var(--color-accent)", color: "var(--color-page)", borderRadius: "var(--radius-card)" }}>{children}</button>;
}
TSX
cat > src/components/Badge.tsx <<'TSX'
export function Badge({ children }: { children: React.ReactNode }) {
  return <span style={{ background: "#0ea5e9", color: "white", borderRadius: 999 }}>{children}</span>;
}
TSX
g add -A && g commit -qm "ledgerly with its design guide"
