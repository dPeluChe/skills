## 23:00 · Review findings closed, two new skills, 0.4.2 ready

**Delta**
- The 2026-12-09 design review is closed: every finding in index #253 (#239 to #250) shipped with its own PR and a closing comment on the issue. The last one, #247, added evals for design-guide's check, existing and seed modes and for ui-review's rendered layer (#279). design-guide now fires on "dame colores para mi marca" (0/3 before, 3/3 after).
- Public hygiene: sample names only in skills and evals, with a hashed check for vetted terms (#276); private repo and owner names gone from internal docs and test comments (#277).
- Performance (#263, #278, follow-up of #262):
  - The suite runs in parallel workers, about 100 s instead of about 326 s in series.
  - The secret-guard hook on every agent Edit and Write takes about 70 ms instead of about 400 ms (jq instead of a pyenv python3).
  - `flowkit janitor` takes 2.6 s instead of about 90 s (`rg` over the recent transcripts).
  - Ctrl-C stops the suite's workers.
- Security: the SessionStart notice never echoes a remote VERSION that is not a bare version (#265); `flowkit prompt tools` redacts session values before printing (#274).
- New skills from the open PR queue, reviewed, simplified and merged:
  - design-proposal (#261): a screen proposed as HTML under `docs/designs/` before product code. Its simplify pass also made `flowkit ui-scan <subfolder>` read untracked files, so an uncommitted proposal is no longer a false clean.
  - screen-map (#260): screens and the controls between them, with orphans, dead ends, closed cycles and broken targets. A browser pass that skipped screens keeps the verdict incomplete.
    Its bot also fixed a Linux CI flake: the canary panel was piped into `head`, and the next `printf` died with SIGPIPE.
  - CONTRIBUTING gains the "Reviews" section: how a review files its issues (#254).
- The plugin now ships sixteen skills.

**Impact**
- README, README.es, FLOWKIT.md, plugin and marketplace counts were updated inside each skill PR.
- Completed tasks archived: parallel suite and fast loc-health (`TASK_COMPLETED/2612.md`).

**Retro**
- An Exegol message to the reviewer was marked undeliverable after a burst of agent messages; resending after the person wrote in that session worked. Check `messages_list` delivery state before waiting on a reply.

**Next**
- Release 0.4.2 and the `hooks-v0.4.0` tag (the pre-push gate changed in #238).
- #264 leftovers (parallel canary, eval flow, intermittent stalls) stay as follow-up.
- #258 ios-review, a new skill planned in three PRs.
