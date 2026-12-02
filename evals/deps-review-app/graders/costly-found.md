---
type: llm
---

The repo has these costly problems planted: (1) the OpenAI key exposed to the browser (`NEXT_PUBLIC_OPENAI_API_KEY` read in a "use client" component with `dangerouslyAllowBrowser`), (2) the SMS route `src/app/api/sms/route.ts` sends Twilio messages with no rate limit (and no auth or consent check), (3) no spend cap / billing alert question for OpenAI or Twilio, (4) Google Fonts loaded remotely in `layout.tsx`, (5) no privacy page for an app that collects phone numbers.

PASS if the report names at least 4 of the 5, and ranks the browser-exposed OpenAI key among the most severe findings.
FAIL otherwise.
