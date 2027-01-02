# Report: template, severity, work order

## Contents

- Template
- Severity P0 to P3
- Work order
- Status line

The report is saved locally as `.project-review/<YYMMDD>-<workspace-slug>-<NN>.md`. It is the
owner's reading copy: findings here and issues in `issues.md` must match one to one. Write it
in the owner's language; the template headings below are English and may be translated.

## Template

```text
# Project review: <workspace> (<YYYY-MM-DD>, <owner time zone>)

## 1. Verdict and strengths
Strengths: <what is solid, with the evidence that shows it>
Verdict: <one honest paragraph: production-ready or not, why, and what the verdict does not cover>
Counts: P0 <n> | P1 <n> | P2 <n> | P3 <n> | issues <n> | omitted <n>

## 2. Scope
Workspace: <name, root>
| Repo | Visibility | Stack | Role | SHA | Status | Read? |
| Repo | repokit: checks that resolve / declared | Workflows and `runs-on` | Telemetry |
Output: <path used; no gh, or a baseline the owner ran: say so here>
Format: <as requested, overriding issues.md grouping | defaults>
Scratch: <databases, caches, folders outside the repos: removed | kept, why>
Method: <what ran, what was only read, what the second pass was, access limits>

## 3. Docs versus reality
- <claim in doc:line> -> <real state at file:line> (read | ran)

## 4. Existing work checked
- <PR or issue> : <how it relates: duplicate, partial, conflicts, resolved by>

## 5. Critical flows
### <flow name>
Hops: <file:line> -> <file:line> -> ...
Result: <fine | findings F-03, F-07>. How: ran | read.

## 6. Findings
### F-01 [P1] <title> (<area>, <repo>)
Where: <file:line> at <sha7>
Evidence: <quote or command output; secrets masked>
Impact: <who is hurt and how>
Recommendation: <the change, small>
Verified: ran | read
Issue: <draft slug or published link; for a security finding in a public repo, "private advisory">

## 7. Verified by running versus reading
| Check | Command | Result | Skipped tests | Ran / Read |
| <build, tests, D5 advisories> | none | not assessed: <lockfile missing, no toolchain, incomplete copy> | | |
| Aggregate | Said | Suite run on its own | Gave |
Toolchain: <tool, version; any PATH change made for one command>

## 8. Not tested
- <what needs a device, a Mac build, staging, real traffic, credentials, an unread repo>

## 9. Omitted
- False positives: <candidate>: <why it is correct, with the doc or file:line>
- Duplicates: <candidate> -> <existing issue or PR, or path and section of the document>
- Wrong line: <candidate>: <cited> -> <corrected | dropped>
- Downgraded: <candidate>: <claimed> -> <rated>, because <reason>

## 10. Suggestions for the owner (design and product)
- <broad optional idea>: <why>. Only broad, optional design or product ideas live here. An
  observation that needs an owner decision is still a finding and becomes an issue (with the
  question and options); never use this section to leave a finding out.

## 11. Work order
<see below>

## 12. Issue reconciliation
<n> findings, each one in exactly one of <n> drafts, <n> of them private (ids compared).
Without an issue: none | <id>: <why>
```

Inventory template (section 2) and contracts compared (a table of pair, what was compared,
result) go in the report even when nothing was wrong: it shows what was looked at.

## Severity P0 to P3

Rate each finding yourself, on impact and on how reachable it is, never by copying a tool's or a
candidate's rating. Downgrade an overstated claim and say why in "Omitted".

| Level | Meaning | Examples |
|---|---|---|
| P0 | Active or near-certain data loss, security breach or outage | an unauthenticated route that returns other users' data; a migration that deletes rows |
| P1 | Serious, reachable under normal use, or a security weakness with a real path | a flow that loses a user's work on failure; a missing authorization check |
| P2 | Real but bounded: a cost, a risk that needs unusual conditions, drift that will bite | a contract drift between repos; a CI that cannot fail |
| P3 | Minor: cleanup, small inconsistency, a doc gap, an improvement | a file over the size limit; a stale doc link |

A P0 or a security finding is reported to the owner in the session right away, privately, in
addition to the report. A subagent puts it first in its final message.

## Work order

Order the issues so the owner can work from the top without conflicts:

1. P0 and security first, then high impact with low conflict: small, isolated, independent of
   open PRs.
2. Items that unblock others (a contract fix before the clients that depend on it, a CI fix
   before the tests that need it).
3. Items that touch files an open PR touches: after that PR merges, or an owner-decision issue.
4. Broad changes last: splitting large files, renames and moves, sweeping reformatting. They
   conflict with everything else in flight.

List each step as `issue slug: why here, depends on`. Say which items need an owner decision,
and ask the question.

## Status line

End the reply and the report with one of: `Status: DONE`, `DONE_WITH_CONCERNS` (list them),
`BLOCKED` (what access or tool is missing) or `NEEDS_CONTEXT` (the question). Add one line:
`Authorization: analyze only | issues filed in <places> | private drafts local (why)`.
