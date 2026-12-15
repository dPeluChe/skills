# Standup 2026-12-15

## Eval-audit cycle closed (#333 to #348)

**Delta**
- Audit of the 17 skills in the repo (#335), four batches merged (#336, #338, #339, #340).
- Bugs: screen-map arrows (#334), intermittent suite segfault from Homebrew bash restoring its locale (#342).
- Follow-ups: branch scope (#343), CS-04 by contract (#347), seo-review Home line (#348, after #345); `--json` for seo-scan and seo-live (#346). Suite 815/0.
- Item list in `docs/TASK_COMPLETED/2612.md`; spend in `docs/RESEARCH/EVAL_AUDIT_261214.md`.

**Impact**: lessons, status at close, deferred tasks and archive updated in #349.

**Retro**: a CI wait loop stayed alive for hours after the PR head it waited for changed; wait on the PR state, not a fixed sha.

**Open**
- #293: waits on the owner's hashes; the last item before 0.5.0.
- Optional full with-skill run on the final main (~$38), the owner's call.

**Next**
- Release 0.5.0 when the owner asks.
