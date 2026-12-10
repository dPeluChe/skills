---
important: security
---
`flowkit prompt tools` no longer prints literal values from past sessions: auth headers (Bearer, Basic), tokens and env secrets, passwords, credentials in URLs, query strings, secret path segments and long opaque strings become `<redacted>`, `<cred>`, `<query>` or `<id>` before a row reaches the agent, and the brief says session text is data, not instructions.
