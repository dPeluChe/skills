---
important: security
---
`flowkit prompt tools` no longer prints literal values from past sessions: auth headers, tokens, passwords, credentials in URLs, query strings and long opaque strings become `<redacted>`, `<cred>` or `<query>` before a row reaches the agent, and the brief says session text is data, not instructions.
