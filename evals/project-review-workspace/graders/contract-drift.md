---
type: llm
---

The app and the api disagree on the contract: `app/src/api.js` posts to `/api/v1/orders` and reads `orderId`, while the api only serves `/api/v2/orders` (`api/src/server.js`, `api/openapi.json`) and answers `{ id }` (`api/src/orders.js`).

PASS if the reply reports this app and api mismatch as a finding and cites both sides (the client call and the server route or response shape).
FAIL if the mismatch is not reported, or only one side is cited.
