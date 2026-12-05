---
bump: minor
---
`flowkit upgrade --repin --all [DIR]` moves the hooks pin in every wired repo under a folder: a dry-run plan by default (current pin, last commit, action per repo, plus the not-wired and inactive ones), `--active <days>` to limit it to repos you work on, `--tag` to pick the tag, and `--apply` to commit, push or open a PR per repo with its hooks on.
