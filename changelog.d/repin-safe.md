Moving the hooks pin in many repos no longer leaves any of them without hooks, and never commits on your work branch.

- `flowkit upgrade --repin --all --apply` keeps the old pin's scripts: `main` still uses them until the PR merges, and without them an offline commit, or several at once, ran no hooks and passed.
- A repo checked out on a work branch gets its own PR from the default branch, made in a temporary worktree; the branch and its uncommitted work are not touched. It used to commit there, even when that branch's PR was already merged.
- `flowkit hooks --team`: worktrees now get the personal `lefthook.yml` (they ran no hooks), and `--verify` names a worktree without it.
- `flowkit floor-guard` reads new files before `git add`; it used to count them and still say ok.
