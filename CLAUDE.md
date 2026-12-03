# CLAUDE.md

@AGENTS.md

@~/.agents/skills/FLOW_CLAUDE.md

## preship config

```yaml
lint: shellcheck -x scripts/*.sh bin/flowkit scripts/lib/*.sh scripts/tests/*.sh hooks/harness/*.sh .lefthook/*/*.sh
# typecheck: (n/a -- shell)
# build: (n/a -- no build artifact)
test: bash scripts/test-hooks.sh
checks:
  - bin/flowkit docs-health
  - bash scripts/fragment-check.sh
merge_policy: auto        # practica real: suite verde = merge (los agentes ya lo hacen)
loc_limit: 500
simplify: 500
```
