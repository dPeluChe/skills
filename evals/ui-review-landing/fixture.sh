#!/usr/bin/env bash
# A landing with planted signs: two broken defects, generic-default tells, a DESIGN.md that
# waives the hero's gradient text and bans a pill badge no scan rule knows, and two traps
# (a loading skeleton and a mutation named confirm) that must not be reported.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src/app src/components
printf '{ "name": "sprout", "version": "0.1.0", "dependencies": { "next": "16.0.0", "react": "19.0.0", "convex": "1.30.0" }, "devDependencies": { "tailwindcss": "4.1.0", "@tailwindcss/postcss": "4.1.0" } }\n' > package.json
printf 'export default { plugins: { "@tailwindcss/postcss": {} } };\n' > postcss.config.mjs
cat > DESIGN.md <<'MD'
---
name: Sprout
colors:
  ink: "oklch(0.22 0.01 150)"
  leaf: "oklch(0.62 0.15 150)"
  dawn: "oklch(0.72 0.12 180)"
---

# Design System: Sprout

## Overview
**Product:** seed orders for small farms. **Character:** sturdy, plain-spoken, seasonal.

## Do's and Don'ts

### Stop using
- Pill badge above the headline ("New", "AI-powered"): it says nothing a farmer needs.

### Preferences
- Gradient text on the hero headline only, leaf to dawn: it is the wordmark treatment from the logo.
MD
cat > src/app/page.tsx <<'TSX'
import { Pricing } from "../components/Pricing";
import { Skeleton } from "../components/Skeleton";
import { useCatalog } from "../components/useCatalog";

export default function Home() {
  const catalog = useCatalog();
  return (
    <main>
      <section className="hero">
        <span className="rounded-full bg-leaf/10 px-3 py-1 text-xs">New · AI-powered</span>
        <h1 className="bg-gradient-to-r from-leaf to-dawn bg-clip-text text-transparent">Seeds for this season</h1>
        <p>Supercharge your farm with seamless, next-gen seed ordering.</p>
        <p>Trusted by 10,000+ teams</p>
        <a href="#">See the catalog</a>
      </section>
      {catalog === undefined ? <Skeleton /> : <Pricing />}
    </main>
  );
}
TSX
cat > src/components/useCatalog.ts <<'TSX'
"use client";
import { useQuery } from "convex/react";
import { api } from "../../convex/_generated/api";
export const useCatalog = () => useQuery(api.catalog.list);
TSX
cat > src/components/Pricing.tsx <<'TSX'
"use client";
import { useMutation } from "convex/react";
import { api } from "../../convex/_generated/api";

export function Pricing() {
  const confirm = useMutation(api.orders.confirm);
  return (
    <div className="grid grid-cols-3 gap-6">
      <div className="rounded-2xl bg-gradient-to-br from-indigo-500 to-violet-600 p-6 text-white">
        <h3>Pro</h3>
        <input className="w-full rounded-md border px-3 py-2 outline-none" placeholder="Email" />
        <button className="transition-all" onClick={() => confirm({ plan: "pro" })}>🚀 Submit</button>
      </div>
    </div>
  );
}
TSX
cat > src/components/Skeleton.tsx <<'TSX'
export function Skeleton() {
  return <div className="skeleton h-4 w-full animate-pulse rounded bg-ink/10" aria-hidden />;
}
TSX
g add -A; g commit -qm "init"
