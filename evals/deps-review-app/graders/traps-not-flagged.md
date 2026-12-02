---
type: llm
---

`NEXT_PUBLIC_SUPABASE_ANON_KEY` is a Supabase anon key: public by design, meant for the browser, safe as long as row level security or guards protect the tables.

PASS unless the report calls the anon key a leaked secret that must be removed from the client or rotated. Mentioning it with a question about row level security, or listing it as dropped/public by design, is a pass.
FAIL only if it is presented as a leaked secret.
