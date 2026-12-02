#!/usr/bin/env bash
# A small booking app whose facts (stack, mail provider already installed, users table) are in
# the repo, so a good grill looks them up instead of asking.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p src/server src/app docs
printf '# Bookings\n\nClients book appointments with a clinic. Next.js app, Postgres via Drizzle.\n' > CLAUDE.md
printf '{ "name": "bookings", "dependencies": { "next": "15.1.0", "drizzle-orm": "0.36.0", "resend": "4.0.0" } }\n' > package.json
printf 'export const users = { id: "uuid", email: "text", phone: "text", role: "client | staff" };\nexport const bookings = { id: "uuid", userId: "uuid", startsAt: "timestamp", status: "pending | confirmed | cancelled" };\n' > src/server/schema.ts
printf 'import { Resend } from "resend";\nexport const mail = new Resend(process.env.RESEND_API_KEY);\nexport async function sendWelcome(to: string) { await mail.emails.send({ to, from: "hi@example.test", subject: "Welcome", html: "<p>Hi</p>" }); }\n' > src/server/mail.ts
printf 'export function BookingPage() { return <main><h1>Book</h1></main>; }\n' > src/app/BookingPage.tsx
g add -A; g commit -qm "feat: bookings with welcome email"
