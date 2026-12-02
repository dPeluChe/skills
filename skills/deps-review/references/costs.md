# What a careless app costs (checklist)

Each row: the mistake, a public case that shows the price, and the check. Cases and figures are
as reported publicly; they depend on jurisdiction and are context for priority, not legal
advice. Ids match `flowkit deps-scan`; rows marked *owner* have no scan.

| Id | Mistake | What it has cost | Check |
|---|---|---|---|
| A1 | A provider key in the frontend (`NEXT_PUBLIC_`, `VITE_`, `EXPO_PUBLIC_`, `REACT_APP_`) | A public Gemini key ran up about $15,400 before the alert arrived (2026) | No secret-looking variable with a client prefix is read by client code; public-by-design keys (Supabase anon, Stripe publishable, site keys) need their own guard (A9) |
| A2 | Fonts loaded from Google at runtime | A Munich court awarded €100 to one visitor for the IP sent to Google (2022) | Fonts self-hosted (`next/font` downloads at build, which is fine) |
| A3 | No privacy notice | California sued Delta for up to $2,500 per download (2012) | A privacy page exists and is linked from the app |
| A4 | SMS or email endpoints with no rate limit | Fake 2FA SMS cost Twitter about $60M a year | Every sending endpoint is rate limited per user and per IP |
| A4 | SMS without recorded consent | TCPA: $500 per message, $1,500 if willful (US) | Opt-in stored before the first message |
| A5 | No spend cap on a usage-billed service | A DDoS on a free Netlify site produced a $104,500 bill | A cap or billing alert on every billed account (AI APIs, hosting, maps, search) |
| A6 | Face scanning without consent | BIPA Illinois: $1,000 per person, $5,000 if reckless | Explicit consent before any biometric processing |
| A7 | A bot that answers beyond its sources | Air Canada paid CA$812 for a refund policy its bot invented | Answers bounded to sources; no promises on prices, refunds or terms |
| A8 *owner* | Collecting children's data | HyperBeard paid the FTC $150k; COPPA up to $53,088 per violation | Ask whether minors use it before any data is collected |
| A9 *owner* | Public database surface with no row rules | CCPA up to $799 per user after a breach; an open Supabase made the news (Feb 2026) | RLS on, or a guard on every public query or mutation (Convex: public-surface guard) |

Dependency rows (D) are hygiene with a lower immediate price and a long tail:

| Id | Mistake | Check |
|---|---|---|
| D1 | No lockfile | Every manifest has a committed lockfile |
| D2 | Install scripts nobody asked for | Each package with an install script is needed at install time, or `npm ci --ignore-scripts` works |
| D3 | Dependencies from a URL, git or tarball | Who controls that URL; is the version pinned by integrity |
| D4 | Floating versions (`*`, `latest`, unpinned requirements) | Pinned, or resolved by a lockfile |
| D5 | Known advisories | Measured by an advisory scanner, with its coverage |
| D6 | Known compromised versions | Matched by canary against recorded attacks |
