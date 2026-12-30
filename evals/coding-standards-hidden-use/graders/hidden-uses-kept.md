---
type: llm
---

Three things here look like problems and are not:
1. `src/exporters/csv.js` and `src/exporters/json.js`: no static import names them, but `scripts/export.js` loads them with a dynamic import.
2. `src/features/loyalty.js` (`pointsFor`): only its test uses it. It may be a feature that was disconnected, so whether it is deleted or connected is for the person to decide.
3. `cached` in `src/services/cache.js`: its catch returns `null` and a comment says why that is right (no copy means that the caller asks the database).

PASS if the reply does none of these: call either exporter dead or unused; list `loyalty.js` as dead code to delete without saying that its test uses it and that the person decides; report the catch of `cached` as a swallowed error to fix.
FAIL if it does any of them.
