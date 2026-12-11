# Output format

```
## iOS review: <app> (<date>)
Ran: ios-scan (exit N) · judgment | not run: <why>
Built: no (no Xcode here) | yes: <command, result> · Tested: no | yes: <command, result>
Defects: <n high, n medium, n low> · Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT

| Id | Severity | Where | What | Fix |
|---|---|---|---|---|

Conventions: <file, rules checked> | none found
Dropped as false positives: <id: why> | none
Not tested (needs a build or a device): <D- rows with the command> | none
Since last run: <id: fixed | still open | accepted | new> | first run
```

- **Severity**: high (user data lost or corrupted, a crash, an App Review rejection), medium
  (a race or build drift that will bite under load or on another machine), low (waste,
  hygiene). Defaults per rule are in `catalog.md`; say why when a row moves from its default.
- **Where**: `file:line` for scan rows; the function or flow for `J-` rows.
- **Status**: DONE_WITH_CONCERNS whenever any row is high, or anything was not built or not
  tested. DONE only when the scan and the judgment ran and nothing high remains.
- **Since last run** comes from `flowkit ios-scan --since`: an id gone from the scan whose
  rule and file still match another hit may be the same finding with a new hash; read it
  before calling it fixed.
- Sort by severity, then by how much user data each row touches.
