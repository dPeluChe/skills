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
#   45-workspace-root.sh   workspace roots: lock-root stub, --team config, verify at a root, orphans
#   46-global-wrappers.sh  global chain wrappers: check, notice, restore; git-guard on lefthook
#                          install; the pre-push gate drops the hook's GIT_DIR
#   47-workspace-init.sh   workspace init: templates, lock canary vs real commits, empty workspace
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
#   91-seo-json.sh         seo-scan --json: schema, stable fingerprints, text and exit codes kept
#   91-seo-live.sh         seo-live against a local fixture server (offline), and its --json
#   91-seo-scan.sh         built-site SEO: eval fixture found, traps skipped, no build exits 2
#   92-deps-scan.sh        deps/app-cost: eval fixture found, clean only 'among assessed', unread lock, empty
#   93-text-scan.sh        prose tells: ES slop, clean human ES, evasion and chatbot residue, EN stdin, too short
#   94-workspace-health.sh workspace root vs sub-repos: clean, climb from a sub-repo, drift,
#                          repos.txt URLs, allowlist globs, empty workspace
#   95-lint-health.sh      lint-health: blanket eslint-disable vs scoped-reasoned,
#                          config off-rules, ignored source, --measure, dispatch
#   95-ui-scan.sh          ui-scan: planted signs, traps, stable ids, ignore file
#   95-ui-scan-ids.sh      ui-scan: each rule id on its planted line, near misses clean
#   95-ui-scan-motion-a11y.sh  ui-scan: UI-41..47 motion cost and source a11y, near misses
#   96-design-health.sh    DESIGN.md: frontmatter, section order, token/@ refs, color drift
#   96-ios-scan.sh         ios-scan: IOS-01..13 planted vs safe twins, rule ids, --since, ignore
#   96-ios-scan-checks.sh  ios-scan: IOS-14..21 a11y, l10n, CI and shims, rule ids, safe twins
#   96-ios-scan-security.sh  ios-scan: IOS-29, IOS-07 per extension, IOS-12 render path
#   96-ios-compare.sh      ios-compare: IOS-22..27 across apps, rule ids, blueprint, ignore
#   96-screen-map.sh       screen-map: routes, edges, orphans, dead ends, cycles, 404s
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
# Modules are sourced in lexical order, in ONE shell per worker, so they share the
# helpers and accumulate into the same counters. Workers: FLOWKIT_TEST_JOBS (default
# the CPU count, at most 4); each runs a balanced group of modules with its own $TMP,
# and the runner sums their verdicts. FLOWKIT_TEST_JOBS=1 is the old serial run.
# FLOWKIT_TIMINGS=1 prints each module's time; one over FLOWKIT_SLOW_MODULE seconds
# always prints "! slow module" with the load average.
# Output contract (consumed by the Makefile and habit): final line
# "test-hooks: N passed, M failed", exit 0 = all green, 1 = at least one failure.
set -uo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TESTS_DIR="$REPO_DIR/scripts/tests"

_mod_weight() { # seconds a module took in a serial run; groups are balanced on these
  case "$1" in
    90-*) echo 53 ;; 40-*|41-*|70-*) echo 38 ;; 42-*) echo 29 ;; 95-ui-scan.sh) echo 15 ;;
    98-*|50-*|51-*) echo 11 ;; 99-gate.sh) echo 7 ;; 60-*|97-ui-contrast.sh|97-loc-health.sh|91-seo-scan.sh|96-screen-map.sh) echo 5 ;; *) echo 3 ;;
  esac
}

_load() { # 1-minute load average, Linux or macOS
  if [[ -r /proc/loadavg ]]; then awk '{print $1}' /proc/loadavg
  else sysctl -n vm.loadavg 2>/dev/null | awk '{print $2}'; fi
}

_run_parallel() { # $1 = workers; prints each worker's output in turn, then the summed verdict
  local jobs="$1" out m w i min sum_ok=0 sum_ko=0 rc=0 v ok ko
  local -a load=() group=() pids=()
  out="$(mktemp -d)"
  trap 'kill ${pids[*]:-} 2>/dev/null; rm -rf "$out"; exit 130' INT TERM
  for ((i = 0; i < jobs; i++)); do load[i]=0; group[i]=""; done
  while read -r w m; do # longest first, each to the lightest worker
    min=0; for ((i = 1; i < jobs; i++)); do (( load[i] < load[min] )) && min=$i; done
    load[min]=$((load[min] + w)); group[min]="${group[min]} $m"
  done < <(for m in "$TESTS_DIR"/[1-9]*.sh; do m="${m##*/}"; echo "$(_mod_weight "$m") $m"; done | sort -k1,1rn -k2)
  for ((i = 0; i < jobs; i++)); do
    [[ -n "${group[i]}" ]] || continue
    FLOWKIT_TEST_MODULES="${group[i]}" bash "$0" > "$out/$i.log" 2>&1 < /dev/null &
    pids[i]=$!
  done
  for ((i = 0; i < jobs; i++)); do
    [[ -n "${pids[i]:-}" ]] || continue
    wait "${pids[i]}" || rc=1
    echo "── worker $((i + 1)):${group[i]}"
    v="$(tail -n 1 "$out/$i.log")"
    if [[ ! "$v" =~ ^test-hooks:\ [0-9]+\ passed,\ [0-9]+\ failed$ ]]; then
      cat "$out/$i.log"; echo "✗ worker $((i + 1)) ended without a verdict"; sum_ko=$((sum_ko + 1)); continue
    fi
    sed '$d' "$out/$i.log"
    read -r _ ok _ ko _ <<< "$v"; sum_ok=$((sum_ok + ok)); sum_ko=$((sum_ko + ko))
  done
  trap - INT TERM
  rm -rf "$out"
  echo "──"
  echo "test-hooks: $sum_ok passed, $sum_ko failed"
  [[ "$sum_ko" -eq 0 && "$rc" -eq 0 ]]
}

if [[ -z "${FLOWKIT_TEST_MODULES:-}" ]]; then
  _cpu="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)"; (( _cpu > 4 )) && _cpu=4
  _jobs="${FLOWKIT_TEST_JOBS:-$_cpu}"
  [[ "$_jobs" =~ ^[0-9]+$ && "$_jobs" -ge 1 ]] || _jobs=1
  if (( _jobs > 1 )); then _run_parallel "$_jobs"; exit $?; fi
fi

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
  _dt=$((SECONDS - _t0)); _m="${module##*/}"
  [[ -z "${FLOWKIT_TIMINGS:-}" ]] || echo "[time] ${_dt}s $_m"
  # the load names the usual cause: a slow module is CPU contention, not a hang (#264)
  (( _dt < ${FLOWKIT_SLOW_MODULE:-150} )) || echo "! slow module: ${_dt}s $_m (load $(_load))"
done

# ── verdict ────────────────────────────────────────────────────────────────
echo "──"
echo "test-hooks: $PASS passed, $FAIL failed"
[[ "$FAIL" -eq 0 ]] || exit 1
exit 0
