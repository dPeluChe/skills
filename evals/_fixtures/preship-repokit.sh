#!/usr/bin/env bash
# The commands live in .repokit.yml and nowhere else. With repokit on the PATH the agent can run
# `repokit gate`; without it, each command. The graders take both.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p scripts src
printf '# CLAUDE.md\n\nInventory app. Plain JavaScript, no build step.\n' > CLAUDE.md
printf 'checks:\n  lint: bash scripts/lint.sh\n  test: bash scripts/test.sh\n  api:\n    run: bash scripts/api-smoke.sh\n    when: "api/**"\npush: [lint]\n' > .repokit.yml
printf '#!/usr/bin/env bash\necho "0 problems (0 errors, 0 warnings)"\n' > scripts/lint.sh
printf '#!/usr/bin/env bash\necho "4 passed"\n' > scripts/test.sh
printf '#!/usr/bin/env bash\necho "cannot reach the api" >&2; exit 1\n' > scripts/api-smoke.sh
echo 'export const items = [];' > src/items.js
g add -A; g commit -qm "chore: init"
g remote add origin https://github.com/example-org/inventa.git
g checkout -qb feat/search
printf 'export function search(q) {\n  if (!q) return [];\n  return [q];\n}\n' > src/search.js
g add -A; g commit -qm "feat: search"
