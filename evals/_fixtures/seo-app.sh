#!/usr/bin/env bash
# An internal admin app behind a login, built to dist/ with no noindex anywhere, no
# description, no Open Graph and no sitemap: only the missing noindex is a finding.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p dist/assets src/pages
cat > dist/index.html <<'HTML'
<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Ledger</title>
<link rel="stylesheet" href="/assets/app.css"></head>
<body><div id="root"></div><script type="module" src="/assets/app.js"></script></body></html>
HTML
printf 'console.log("ledger admin")\n' > dist/assets/app.js
printf 'body{margin:0}\n' > dist/assets/app.css
cat > src/router.tsx <<'TSX'
import { Login } from "./pages/Login";
import { Invoices } from "./pages/Invoices";
export const routes = [
  { path: "/login", element: <Login /> },
  { path: "/invoices", element: <Invoices />, auth: true },
];
TSX
printf 'export function Login() { return <form>Sign in</form>; }\n' > src/pages/Login.tsx
printf 'export function Invoices() { return <table />; }\n' > src/pages/Invoices.tsx
printf '{ "name": "ledger-admin", "private": true, "scripts": { "build": "vite build" } }\n' > package.json
g add -A; g commit -qm init
