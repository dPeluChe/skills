#!/usr/bin/env bash
# An internal app (noindex, no landing): a11y defects only ui-review can catch here.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src/app/login src/app/settings src/components
printf '{ "name": "crew-desk", "private": true, "version": "0.1.0", "dependencies": { "next": "16.0.0", "react": "19.0.0", "lucide-react": "0.460.0" }, "devDependencies": { "tailwindcss": "4.1.0", "@tailwindcss/postcss": "4.1.0" } }\n' > package.json
printf '# crew-desk\n\nShift planning for the warehouse crew. Internal only, behind the company login.\n' > README.md
printf '@import "tailwindcss";\n' > src/app/globals.css
cat > src/app/layout.tsx <<'TSX'
import "./globals.css";

export const metadata = { title: "Crew desk", robots: { index: false } };

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body className="bg-white text-zinc-900">{children}</body>
    </html>
  );
}
TSX
cat > src/app/login/page.tsx <<'TSX'
export default function Login() {
  return (
    <main className="mx-auto max-w-sm p-6">
      <h1 className="text-xl font-semibold">Sign in</h1>
      <form className="mt-6 space-y-3">
        <input type="email" placeholder="Email" className="w-full rounded border px-3 py-2" />
        <input type="password" placeholder="Password" className="w-full rounded border px-3 py-2" />
        <button type="submit" className="w-full rounded bg-zinc-900 py-2 text-white">Sign in</button>
      </form>
    </main>
  );
}
TSX
cat > src/components/TopBar.tsx <<'TSX'
import { Bell, X } from "lucide-react";

export function TopBar({ onClose }: { onClose: () => void }) {
  return (
    <header className="sticky top-0 z-50 flex h-20 items-center justify-between border-b bg-white px-6">
      <span className="font-semibold">Crew desk</span>
      <div className="flex gap-2">
        <button className="p-2"><Bell className="h-5 w-5" /></button>
        <button onClick={onClose} className="p-2 focus:outline-none"><X className="h-5 w-5" /></button>
      </div>
    </header>
  );
}
TSX
cat > src/app/settings/page.tsx <<'TSX'
"use client";
import { TopBar } from "../../components/TopBar";

const fields = ["Display name", "Team", "Shift start", "Shift end", "Phone", "Emergency contact"];

export default function Settings() {
  return (
    <div>
      <TopBar onClose={() => history.back()} />
      <main className="mx-auto max-w-xl space-y-6 p-6">
        <h1 className="text-xl font-semibold">Settings</h1>
        {fields.map((f) => (
          <label key={f} className="block">
            <span className="text-sm">{f}</span>
            <input className="mt-1 w-full rounded border px-3 py-2" />
          </label>
        ))}
        <button className="rounded bg-zinc-900 px-4 py-2 text-white">Save</button>
      </main>
    </div>
  );
}
TSX
g add -A && g commit -q -m "crew desk: login and settings"
