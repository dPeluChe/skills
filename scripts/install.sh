#!/usr/bin/env bash
# shellcheck disable=SC2034  # most globals set here are consumed by the lib/ modules
# Entry point: parse mode/flags, source scripts/lib/*.sh, dispatch. Modes:
# docs/GUIDES/FLOWKIT.md (or `flowkit help`); module map: docs/ARCHITECTURE/FLOWKIT_INTERNALS.md
set -euo pipefail

# bin/flowkit resolves its own symlink (resolve_self) and runs this file by its real path
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

AGENTS_DIR="${AGENTS_SKILLS_DIR:-$HOME/.agents/skills}"
CLAUDE_DIR="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"
BIN_DIR="${FLOWKIT_BIN_DIR:-$HOME/bin}"
HARNESS_LINK="${AGENTS_HOOKS_DIR:-$HOME/.agents/hooks-harness}"
CLAUDE_SETTINGS="${CLAUDE_SETTINGS_FILE:-$HOME/.claude/settings.json}"
MODE="sync"; COPY=0; PROBLEMS=0; TARGET_REPO=""; TEAM=0; INCLUDE_PARENT=0; LOCK_ROOT=0
VERIFY_ONLY=0; VERIFY_CODE=0; REBASELINE=0; VERIFY_FAILED=0; REPIN=0; REPIN_DRY=0; UPGRADE_HELP=0; UPGRADE_QUIET=0; REPIN_ALL=0; REPIN_APPLY=0; REPIN_DIR=""; REPIN_ACTIVE=""; REPIN_TAG=""; REPIN_MD=0; LAST_VERIFY_RC=0; LINT_MEASURE=""; LINT_CANARY=0
PASS_ARGS=()

case "${1:-}" in
  --check)   MODE="check"; shift ;;
  --prune)   MODE="prune"; shift ;;
  --copy)    COPY=1; shift ;;
  --upgrade)
    MODE="upgrade"; shift
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --repin) REPIN=1; shift ;;
        --dry-run) REPIN_DRY=1; shift ;;
        --quiet|-q) UPGRADE_QUIET=1; shift ;;
        -h|--help) UPGRADE_HELP=1; shift ;;
        --all)
          REPIN_ALL=1; shift
          if [[ $# -gt 0 && "$1" != -* ]]; then REPIN_DIR="$1"; shift; fi ;;
        --apply)  REPIN_APPLY=1; shift ;;
        --md)     REPIN_MD=1; shift ;;
        --active) [[ "${2-}" =~ ^[0-9]+$ ]] || { echo "x upgrade: --active needs a number of days" >&2; exit 1; }
                  REPIN_ACTIVE="$2"; shift 2 ;;
        --tag)    [[ $# -ge 2 && "$2" != -* ]] || { echo "x upgrade: --tag needs a hooks-vX.Y.Z tag" >&2; exit 1; }
                  REPIN_TAG="$2"; shift 2 ;;
        *) echo "x unknown upgrade option: $1 (flowkit upgrade --help)" >&2; exit 1 ;;
      esac
    done
    if [[ "$UPGRADE_HELP" == 1 ]]; then MODE="upgrade-help"  # help wins over any bad combination
    elif [[ "$REPIN_ALL" == 1 && "$REPIN" != 1 ]] \
       || [[ "$REPIN_ALL" != 1 && -n "$REPIN_ACTIVE$REPIN_TAG${REPIN_APPLY#0}${REPIN_MD#0}" ]]; then
      echo "x upgrade: --all goes with --repin, and --apply/--active/--tag/--md go with --repin --all" >&2; exit 1
    elif [[ "$UPGRADE_QUIET" == 1 && "$REPIN_ALL" == 1 ]]; then
      echo "x upgrade: --quiet is for one repo; --repin --all already prints one line per repo" >&2; exit 1
    elif [[ "$REPIN_DRY" == 1 && ( "$REPIN" != 1 || "$REPIN_APPLY" == 1 ) ]]; then
      echo "x upgrade: --dry-run goes with --repin, never with --apply" >&2; exit 1
    fi
    ;;
  --prompt)
    MODE="prompt"; shift
    PROMPT_USAGE="usage: flowkit prompt hooks [DIR] | flowkit prompt tools [DIR] [--days N]"
    [[ "${1:-}" =~ ^(hooks|tools)$ ]] || { echo "x prompt: $PROMPT_USAGE" >&2; exit 1; }
    PROMPT_TOPIC="$1"; PROMPT_DAYS=60; shift
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --days) [[ "$PROMPT_TOPIC" == tools && "${2:-}" =~ ^[1-9][0-9]*$ ]] \
                  || { echo "x prompt: --days takes a number of days and goes with tools ($PROMPT_USAGE)" >&2; exit 1; }
                PROMPT_DAYS="$2"; shift 2 ;;
        -*) echo "x unknown prompt option: $1 ($PROMPT_USAGE)" >&2; exit 1 ;;
        *)  REPIN_DIR="$1"; shift ;;
      esac
    done
    ;;
  --harness) MODE="harness"; shift ;;
  --notice)  MODE="notice"; shift ;;
  --restore-wrappers) MODE="restore-wrappers"; shift ;;
  --workspace-init)
    MODE="workspace-init"; shift
    [[ "${1:-}" =~ ^[^-] ]] || { echo "x usage: flowkit workspace init <name> [dir]" >&2; exit 1; }
    WS_NAME="$1"; TARGET_REPO="${2:-.}"
    ;;
  --about)   MODE="about"; shift ;;
  --docs-health|--design-health|--workspace-health|--deps-scan)
    MODE="${1#--}"; shift
    [[ $# -gt 0 ]] && { TARGET_REPO="$1"; shift; }
    ;;
  --changelog)
    MODE="changelog"; shift
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --branch) CL_BRANCH=1; shift ;;
        *) TARGET_REPO="$1"; shift ;;
      esac
    done
    ;;
  --loc-health|--ui-scan|--ios-scan|--ios-compare|--seo-scan|--seo-live|--text-scan|--screen-map)
    MODE="${1#--}"; shift
    PASS_ARGS=("$@"); set --
    ;;
  --lint-health)
    MODE="lint-health"; shift
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --measure) LINT_MEASURE="${2:?usage: install.sh --lint-health --measure '<rule>' [--list] [path]}"; shift 2 ;;
        --list) LINT_LIST=1; shift ;;
        --canary)  LINT_CANARY=1; shift ;;
        *) TARGET_REPO="$1"; shift ;;
      esac
    done
    ;;
  --janitor)
    MODE="janitor"; shift
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --base) JANITOR_BASE="${2:?usage: install.sh --janitor [--base <ref>] [path]}"; shift 2 ;;
        *) TARGET_REPO="$1"; shift ;;
      esac
    done
    ;;
  --floor-guard)
    MODE="floor-guard"; shift
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --base) FG_BASE="${2:?usage: install.sh --floor-guard [--base <ref>] [path]}"; shift 2 ;;
        *) TARGET_REPO="$1"; shift ;;
      esac
    done
    ;;
  --repo)
    MODE="repo"; shift
    TARGET_REPO="${1:?usage: install.sh --repo <path> [--team] [--children-only|--include-parent|--lock-root]}"; shift
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --team)           TEAM=1; shift ;;
        --children-only)  INCLUDE_PARENT=0; shift ;;  # default; kept explicit
        --include-parent) INCLUDE_PARENT=1; shift ;;
        --lock-root)      LOCK_ROOT=1; shift ;;
        --verify)         VERIFY_ONLY=1; shift ;;
        --code)           VERIFY_CODE=1; shift ;;
        --rebaseline)     REBASELINE=1; shift ;;
        *) echo "x unknown --repo option: $1" >&2; exit 1 ;;
      esac
    done
    ;;
  --ci)
    MODE="ci"; shift
    TARGET_REPO="${1:?usage: install.sh --ci <path>}"; shift
    ;;
  --unhook)
    MODE="unhook"; shift
    TARGET_REPO="${1:?usage: install.sh --unhook <path>}"; shift
    ;;
esac

if [[ "$MODE" == notice ]]; then
  # a session start waits on this: only the modules the notice reads
  for _mod in util repo-wire verify notice; do
    # shellcheck disable=SC1090  # module set is fixed; SCRIPT_DIR is the real path
    source "$SCRIPT_DIR/lib/$_mod.sh"
  done
  run_notice
fi

FK_LIB_DIR="$SCRIPT_DIR/../.lefthook/lib"
# shellcheck source=.lefthook/lib/common.sh
. "$FK_LIB_DIR/common.sh"
for _mod in util chain repo-wire stamp stamp-shipconfig verify lifecycle notice repin-all prompt lint-health lint-canary loc-health floor-guard docs-health janitor changelog design-health ui-scan ui-checks ios-checks ios-scan ios-compare workspace-health workspace-init text-scan deps-scan seo-scan screen-map ci; do
  # shellcheck disable=SC1090  # module set is fixed; SCRIPT_DIR is the real path
  source "$SCRIPT_DIR/lib/$_mod.sh"
done


case "$MODE" in
  repo)    install_repo ;;
  unhook)  run_unhook ;;
  about)   run_about ;;
  harness) install_harness ;;
  restore-wrappers) run_restore_wrappers ;;
  prompt)  "run_prompt_$PROMPT_TOPIC" ;;
  ci)      run_ci_stamp "$TARGET_REPO" ;;
  upgrade-help) upgrade_usage ;;
  upgrade) if [[ "$REPIN_ALL" == 1 ]]; then run_repin_all
           elif [[ "$UPGRADE_QUIET" == 1 ]]; then
             set +e; ( run_upgrade ) | awk '!/^ok / || /hooks repinned/'; up_rc="${PIPESTATUS[0]}"; exit "$up_rc"
           else run_upgrade; fi ;;
  lint-health)
    if [[ "$LINT_CANARY" -eq 1 ]]; then run_lint_canary "${TARGET_REPO:-.}"
    elif [[ -n "$LINT_MEASURE" ]]; then
      if [[ "${LINT_LIST:-0}" == 1 ]]; then run_lint_measure "$LINT_MEASURE" "${TARGET_REPO:-.}" --list
      else run_lint_measure "$LINT_MEASURE" "${TARGET_REPO:-.}"; fi
    else run_lint_health "${TARGET_REPO:-.}"; fi ;;
  loc-health) run_loc_health ${PASS_ARGS[@]+"${PASS_ARGS[@]}"} ;;
  floor-guard) run_floor_guard "${TARGET_REPO:-.}" ;;
  docs-health) run_docs_health "${TARGET_REPO:-.}" ;;
  workspace-health) run_workspace_health "${TARGET_REPO:-.}" ;;
  workspace-init) run_workspace_init "$WS_NAME" "$TARGET_REPO" ;;
  deps-scan) run_deps_scan "${TARGET_REPO:-.}" ;;
  seo-scan) run_seo_scan ${PASS_ARGS[@]+"${PASS_ARGS[@]}"} ;;
  seo-live) run_seo_live ${PASS_ARGS[@]+"${PASS_ARGS[@]}"} ;;
  janitor) run_janitor "${TARGET_REPO:-.}" ;;
  text-scan) run_text_scan ${PASS_ARGS[@]+"${PASS_ARGS[@]}"} ;;
  changelog) run_changelog "${TARGET_REPO:-.}" ;;
  design-health) run_design_health "${TARGET_REPO:-.}" ;;
  ui-scan) run_ui_scan ${PASS_ARGS[@]+"${PASS_ARGS[@]}"} ;;
  ios-scan) run_ios_scan ${PASS_ARGS[@]+"${PASS_ARGS[@]}"} ;;
  ios-compare) run_ios_compare ${PASS_ARGS[@]+"${PASS_ARGS[@]}"} ;;
  screen-map) run_screen_map ${PASS_ARGS[@]+"${PASS_ARGS[@]}"} ;;
  *)       run_sync "$@" ;;
esac
