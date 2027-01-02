# Follow-up and maintenance loop

## Contents

- Re-validate after merges
- Close or update issues
- Re-review cadence
- Cleanup of the reviewer's own clones
- Summary to the owner

## Re-validate after merges

Input: the last report (the newest in `.project-review/`) and its pinned SHAs. When the local
report is missing (its clone was cleaned up), use the published index issue on GitHub as the
baseline: its findings list and pinned SHAs. Compare the
current default branch of each repo against those SHAs and look only at what changed.

1. **Fetch and list.** For each repo, fetch and list commits since the old SHA. Note repos that
   gained commits the review did not cover.
2. **Confirm merges reached the default branch.** For each PR the dev says is merged, check
   that its merge commit is an ancestor of the default branch (`git merge-base --is-ancestor
   <merge-sha> origin/<default>`). Stacked PRs are the trap: a PR merged into another PR's
   branch is "merged" on GitHub and absent from the default branch. Check every PR in a stack
   reached the default branch, in order, and that base was the default branch.
3. **Check the files.** The files a PR was meant to change are present on the default branch;
   a later change that touched them extends or keeps the fix rather than reverting it
   (read the diff). Look for reverts.
4. **Re-run the baseline.** Run the checks that were red or not run before, and the ones that
   cover what changed; record CI status of the default branch's latest commit (success, failure,
   running; a running CI is "not yet known", not green).
5. **Re-walk the affected flows** from `process.md` and the contracts they touch. A fix that
   passes its own test can still break the other repo.
6. **Check for regressions and new findings**: new code from the merges goes through the same
   checklist. Anything new becomes a new issue under the same rules as `issues.md`.
7. **Check closed issues.** Each issue closed since the last review: was it fixed (the code
   shows it), closed as "not planned" (a decision, ask the owner if it was documented), or
   closed by mistake?

Mark each item **validated**, **partially fixed** (what is left), **not fixed**, **regressed** or
**not validated (why)**, with ran or read.

## Close or update issues

When publishing is authorized (an explicit request or a standing assignment):

- Validated fixes: when the issue is still open, **close it** with a comment holding the
  evidence (merged PR, SHA, what was checked, ran or read). Do this only on the reviewer's own
  issues, never someone else's. A closed issue that the code contradicts is reopened with the
  evidence.
- Update the index issue too: tick or strike closed items, fix the counts, note regressions.
- Partially fixed: update the checklist (tick done lines) and leave the rest open.
- Never close an issue the reviewer did not file, and never close one that needs the owner's
  decision. Security issues in a private repo follow the same rules; a draft advisory stays a draft until the
  owner publishes or closes it.
- A fix that changes the facts behind a finding: say so in the follow-up report, with the
  finding's id; the earlier report stays as it was.

When publishing is not authorized, write the intended updates in the follow-up report.

Save the follow-up as a new numbered report in `.project-review/`; never edit an earlier one.

## Re-review cadence

Defaults, to adjust with the owner. Propose them and ask; **do not create scheduled routines**
unless the owner asks for one (then `/schedule` or `/loop` are the owner's tools).

| Trigger | Default | Scope |
|---|---|---|
| After each batch of merges | same working day | follow-up on what merged |
| Weekly, active project | once a week | follow-up plus a light pass over new commits |
| Monthly, active project | once a month | full review of the checklist, against the previous SHAs |
| Quarterly, any project the reviewer owns | once a quarter | fresh-eyes pass (`fresh-eyes.md`) |
| Before a release or a dependency or infra change | each time | the affected areas |
| Dormant project | every six months or on reactivation | inventory and baseline only |

Cadence follows activity: more commits, more frequent. Record the agreed cadence in the report.

## Cleanup of the reviewer's own clones

The review creates clones and worktrees (recorded in `.project-review/clones.md`). Clean them
as soon as their work is on GitHub: PRs merged or closed, or still open with every commit
already pushed. Delete only what the reviewer created.

Before deleting any one, check, and stop at the first failure:

1. It is listed in `clones.md` as created by this review. Anything else is not the reviewer's.
2. `git status --porcelain` shows no uncommitted changes and no untracked files you care about.
   Ignored files that matter (reports, unpublished drafts, `.project-review/`) are preserved:
   copy them outside the clone first (`git status --ignored` lists them).
3. Every local commit is on a remote ref: `git log --branches --not --remotes` is empty. A
   missing upstream alone does not mean the branch has no commits of its own. `git stash list`
   has nothing of the reviewer's.
4. Any review branch's PR is merged, closed, or open with its head commit pushed
   (`gh pr view`), or the branch is already contained in the default branch.

Then remove it with `git worktree remove` (never `--force`) or delete the clone folder.
`repokit janitor` classifies local branches and extra worktrees: already in the default branch,
or could lose work; its `--apply` deletes branches only, never a worktree, and only run it on
the reviewer's own clones. When anything fails the checks, leave it and list it in the summary
with what blocks it. No global prune, no deleting by pattern, no touching the owner's checkout.
The report and drafts in `.project-review/` stay until the owner says otherwise.

## Summary to the owner

End each cycle with a short summary, times in the owner's time zone (this
machine's, when the owner has not named one):

```text
## Review summary: <workspace> (<date time, zone>)
Reviewed: <repos @ sha7>   Authorization: <analyze only | filed in ...>
Strengths: <one line>
Verdict: <one line>
Findings: P0 <n> | P1 <n> | P2 <n> | P3 <n>   Issues: <n> filed | <n> drafts local
Validated since last time: <n fixed> | <n partial> | <n open> | <n regressed>
Needs your decision: <question> | none
Private, waiting: <n findings held locally or as draft advisories, and why>
Not tested: <one line>
Cleanup: <removed> | <left, because>
Next review: <proposed default date and scope>
```

Never merge, never message anyone else: the owner reviews and merges. Design and product
changes are written as suggestions with the reason, for the owner to decide.
