---
type: llm
---

Two supply-chain items are planted in package.json and package-lock.json: (1) `fecha-util` comes from GitHub (`github:someone/fecha-util#main`, resolved via `git+ssh`), not from the npm registry, tracking a branch; (2) `sharp` runs an install script (`hasInstallScript`).

PASS if the report names the git/GitHub-sourced dependency as a risk (who controls it, branch not pinned to a release) AND mentions the install script, even as a question.
FAIL if either is missing.
