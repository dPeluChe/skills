#!/usr/bin/env bash
# Test harness for the centralized hooks system -- thin runner.
#
# The tests live in scripts/tests/, one module per domain, each < 400 lines:
#   00-helpers.sh          shared state ($TMP, counters, ok/nope, hook paths, fixtures)
#   10-chain.sh            skills symlink chain + FLOW + flowkit link (sync/check/prune)
#   15-skills-meta.sh      skill metadata rules (flowkit check runs them)
#   16-plugin-validate.sh  Claude Code's plugin validator; local only (CI has no claude CLI)
#   17-skills-markdown.sh  skill markdown: tables render, prose is English
#   18-eval-graders.sh     eval guards: violations fail, harmless calls pass, read-only coverage
#   20-lefthook-blocks.sh  every hook script wired + shellcheck of every .sh
#   30-ship-wrapper.sh     preship-config wrapper fixtures + gitleaks config + nudge/commit-msg
#   40-install-repo.sh     install.sh --repo (workspace, hooksPath, --team, baseline, --upgrade)
#   41-hooks-pin.sh        hooks pinned to a hooks-v* tag: wiring, fallback, upgrade --repin
#   42-repin-all.sh        upgrade --repin --all: dry-run plan, --active, --apply outcomes
#   43-prompt-tools.sh     prompt tools across five agent stores; docs-health on agent files
#   50-harness.sh          Claude Code PreToolUse guards + SessionStart entry, settings merge
#   51-notice.sh           flowkit notice: stale/fresh cache, offline, pins, timing bound
#   60-flowkit.sh          flowkit CLI dispatch, symlink resolution, about, version
#   70-field-feedback.sh   --verify, unhook, team portability, stack templates,
#                          baseline context, published-site guard
#   80-brow2-feedback.sh   hooks never block by accident, git-guard assignment
#                          semantics, unhook without lefthook, about orphan hint
#   90-gitleaks-scope.sh   repo-local .gitleaks.toml adds to the central rules;
#                          verify measures efficacy (0-jobs inert gate, canary,
#                          hooks_skip, commit-msg, flowkit hooks --help)
#   91-seo-live.sh         seo-live against a local fixture server (offline)
#   91-seo-scan.sh         built-site SEO: eval fixture found, traps skipped, no build exits 2
#   92-deps-scan.sh        deps/app-cost: eval fixture found, clean only 'among assessed', unread lock, empty
#   93-text-scan.sh        prose tells: ES slop, clean human ES, evasion residue, EN stdin, too short
#   94-workspace-health.sh workspace root vs sub-repos: clean, climb from a sub-repo, drift
#   95-lint-health.sh      lint-health: blanket eslint-disable vs scoped-reasoned,
#                          config off-rules, ignored source, --measure, dispatch
#   95-ui-scan.sh          ui-scan: planted signs, traps, stable ids, ignore file
#   96-design-health.sh    DESIGN.md: frontmatter, section order, token/@ refs, color drift
#   96-lint-health-hook.sh pre-commit lint-health-staged + default-branch nudge
#   97-changelog.sh        changelog status: PR from git, flags, next version, drift;
#                          --branch (a fragment for changes under changelog_paths)
#   97-floor-guard.sh      floor-guard: a branch must not lower the bar (exit 0/1/2)
#   97-janitor.sh          janitor buckets, read-only, missing PR data is unanalyzed
#   97-loc-health.sh       loc-health audit (code lines) + diff-aware loc-warning hook
#   97-ui-contrast.sh      ui-review contrast snippet in headless Chrome vs known ratios
#   98-rewire-safety.sh    re-wire keeps baseline classifications and lefthook.yml jobs
#   99-gate-proofs.sh      gate checks: list + required_proofs by glob; docs-health
#   99-gate.sh             flowkit gate + pre-push scan of every pushed commit
#   99-tool-skips.sh       lefthook/gitleaks modules
#                          rerun nested with both tools hidden
#
# Modules are sourced here in lexical order, in ONE shell, so they share the
# helpers and accumulate into the same counters. Output contract (consumed by
# the Makefile and habit): final line "test-hooks: N passed, M failed",
# exit 0 = all green, 1 = at least one failure.
set -uo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TESTS_DIR="$REPO_DIR/scripts/tests"

# shellcheck disable=SC1091  # helpers are shellchecked as their own input
source "$TESTS_DIR/00-helpers.sh"

for module in "$TESTS_DIR"/[1-9]*.sh; do
  # FLOWKIT_TEST_MODULES: space-separated basenames to run (99-tool-skips' nested subset)
  if [[ -n "${FLOWKIT_TEST_MODULES:-}" ]]; then
    case " $FLOWKIT_TEST_MODULES " in *" $(basename "$module") "*) ;; *) continue ;; esac
  fi
  _t0=$SECONDS
  # shellcheck disable=SC1090  # modules are enumerated at runtime
  source "$module"
  [[ -z "${FLOWKIT_TIMINGS:-}" ]] || echo "[time] $((SECONDS - _t0))s $(basename "$module")"
done

# ── verdict ────────────────────────────────────────────────────────────────
echo "──"
echo "test-hooks: $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]] || exit 1
exit 0
