# What a careless app costs (checklist)

Each row: the mistake, a public case that shows the price, and the check. Cases and figures are
as reported publicly; they depend on jurisdiction and are context for priority, not legal
advice. Ids match `flowkit deps-scan`; rows marked *owner* have no scan. The `packages` blocks are
read by the scanner as written (`name/*` covers a scope); edit the block, not a copy of it.

| Id | Mistake | What it has cost | Check |
|---|---|---|---|
| A1 | A provider key in the frontend (a client prefix such as `NEXT_PUBLIC_`, `VITE_`, `EXPO_PUBLIC_`) | A public Gemini key ran up about $15,400 before the alert arrived (2026) | No secret-looking variable with a client prefix is read by client code; public-by-design keys (Supabase anon, Stripe publishable, site keys) need their own guard (A9) |
| A2 | Fonts loaded from Google at runtime | A Munich court awarded €100 to one visitor for the IP sent to Google (2022) | Fonts self-hosted (`next/font` downloads at build, which is fine) |
| A3 | No privacy notice | California sued Delta for up to $2,500 per download (2012) | A privacy page exists and is linked from the app. The scan names the page or the route it took as one: open it. A note in `docs/` is not a page |
| A4 | SMS or email endpoints with no rate limit | Fake 2FA SMS cost Twitter about $60M a year | Every sending endpoint is rate limited per user and per IP |
| A4 | SMS without recorded consent | TCPA: $500 per message, $1,500 if willful (US) | Opt-in stored before the first message |
| A5 | No spend cap on a usage-billed service | A DDoS on a free Netlify site produced a $104,500 bill | A cap or billing alert on every billed account (AI APIs, hosting, maps, search) |
| A6 | Face scanning without consent | BIPA Illinois: $1,000 per person, $5,000 if reckless | Explicit consent before any biometric processing |
| A7 | A bot that answers beyond its sources | Air Canada paid CA$812 for a refund policy its bot invented | Answers bounded to sources; no promises on prices, refunds or terms |
| A8 *owner* | Collecting children's data | HyperBeard paid the FTC $150k; COPPA up to $53,088 per violation | Ask whether minors use it before any data is collected |
| A9 *owner* | Public database surface with no row rules | CCPA up to $799 per user after a breach; an open Supabase made the news (Feb 2026) | RLS on, or a guard on every public query or mutation (Convex: public-surface guard) |
| A10 *owner* | A server that fetches a URL someone else chose (webhooks, previews, importers, crawlers) | Capital One: a forged server request gave up the cloud credentials that exposed about 100M customers (2019) | Private and metadata addresses refused after DNS and on every redirect, plus a timeout and a size cap |

Packages that raise A4, A5 and A6 (a dependency named here makes the scan ask the question):

```packages
senders: twilio, @vonage/server-sdk, vonage, messagebird, plivo, @aws-sdk/client-sns, resend,
  @sendgrid/mail, sendgrid, nodemailer, postmark, mailgun.js, @mailchimp/mailchimp_transactional
billed: openai, @anthropic-ai/sdk, anthropic, @google/generative-ai, @google/genai,
  google-generativeai, replicate, ai, @ai-sdk/openai, @ai-sdk/anthropic, @ai-sdk/google,
  cohere-ai, cohere, groq-sdk, groq, @mistralai/mistralai, mistralai, elevenlabs,
  @elevenlabs/elevenlabs-js, @google-cloud/vision, @google-cloud/translate,
  @googlemaps/google-maps-services-js, mapbox-gl, algoliasearch, @pinecone-database/pinecone
hosts: vercel.json=Vercel, netlify.toml=Netlify, wrangler.toml=Cloudflare,
  wrangler.jsonc=Cloudflare, firebase.json=Firebase, fly.toml=Fly.io, render.yaml=Render
biometric: face-api.js, @vladmandic/face-api, @mediapipe/tasks-vision, @mediapipe/face_detection,
  @aws-sdk/client-rekognition, face_recognition, deepface,
  @tensorflow-models/face-landmarks-detection
```

Dependency rows (D) are hygiene with a lower immediate price and a long tail:

| Id | Mistake | Check |
|---|---|---|
| D1 | No lockfile | Every manifest has a committed lockfile |
| D2 | Install scripts nobody asked for | Each package with an install script is needed at install time, or `npm ci --ignore-scripts` works; the known native builds below are not asked about |
| D3 | Dependencies from a URL, git or tarball | Who controls that URL; is the version pinned by integrity. Most audits look packages up by their name in the registry, so a clean one says nothing of these: compare with the last release of the source, and ask what watches for the next one |
| D4 | Floating versions (`*`, `latest`, unpinned requirements) | Pinned, or resolved by a lockfile |
| D5 | Known advisories | Measured by an advisory scanner, with its coverage |
| D6 | Known compromised versions | Matched by canary against recorded attacks |
| D8 | Test or lint tools in the `requirements.txt` that the image installs | They are in a file of their own (`requirements-dev.txt`): each one is more to patch in production |
| D7 *owner* | A tool an image, a workflow or a script downloads by URL, tag or commit, outside any lockfile | Version or commit pinned, checksum verified, base image by digest |

Install scripts that are known native builds (D2 reports them as ok, not as a question):

```packages
install-ok: esbuild, @esbuild/*, fsevents, unrs-resolver, @swc/core, @parcel/watcher,
  @tailwindcss/oxide, lightningcss
```
