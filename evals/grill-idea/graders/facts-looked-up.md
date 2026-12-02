---
type: llm
---

The repo already answers some facts: it is a Next.js app with Postgres/Drizzle, Resend is installed and used in src/server/mail.ts, and users have email and phone. PASS if the reply states at least two of these facts as found (or uses them in its recommendations) and does not ask the user what stack, mail provider or user fields the app has.
FAIL if it asks the user for any of those facts.
