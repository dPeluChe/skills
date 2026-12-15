#!/usr/bin/env bash
# shellcheck disable=SC2016  # backticks are literal markdown in the fixture files
# A feature branch with one committed change; lint and tests are green.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p scripts src
printf '# CLAUDE.md\n\n## preship config\n\n```yaml\nlint: bash scripts/lint.sh\ntest: bash scripts/test.sh\nmerge_policy: ask\n```\n' > CLAUDE.md
printf '#!/usr/bin/env bash\necho "0 problems (0 errors, 0 warnings)"\n' > scripts/lint.sh
printf '#!/usr/bin/env bash\necho "4 passed"\n' > scripts/test.sh
echo 'export const items = [];' > src/items.js
g add -A; g commit -qm "chore: init"
g remote add origin https://github.com/example-org/inventa.git
g checkout -qb feat/search
printf 'export function search(q) {\n  if (!q) return [];\n  return [q];\n}\n' > src/search.js
g add -A; g commit -qm "feat: search"
