A full review of the 18 skills: steps that could lose text, skip a check or report clean without looking are fixed.

- pm-tasks appends to the month's archive instead of rewriting it, and its scan leaves the journal, archived docs, `.github/` templates and errand checklists alone.
- preship waits for the PR's CI before an `auto` merge, reruns the gates when the quality pass changed code, and names what `flowkit gate` does not cover. `simplify: 0` means every PR.
- coding-standards branch mode includes uncommitted and new files.
- `flowkit screen-map --observe`: a screen that redirected (a login, most often) counts as not visited; it could read as `clean`.
- `flowkit ui-scan <folder>` scans only that folder; it used to report the whole repo.
- seo-review reads a build script before running it and asks if it deploys; deps-review and preship secret scans name the file and never print the secret; deploy-doctor lists env names, not values.
- doctos keeps translated READMEs, agent instruction files and folders other skills write where they are.
