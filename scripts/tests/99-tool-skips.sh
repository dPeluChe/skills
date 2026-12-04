# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/REPO_DIR come from 00-helpers.sh via the runner
# ── tool skips: a variable set only inside a skipped block once crashed every later module;
# the modules that look for lefthook/gitleaks rerun alone with both hidden, so state
# they take from another module (not 00-helpers.sh) fails here as unbound/not found ──
if [[ -z "${FLOWKIT_TOOLS_HIDDEN:-}" ]] && ! command -v lefthook >/dev/null 2>&1 && ! command -v gitleaks >/dev/null 2>&1; then
  echo "- skip: tool skips: lefthook and gitleaks already missing, the main run covered it"
elif [[ -z "${FLOWKIT_TOOLS_HIDDEN:-}" ]]; then
  _ts_log="$TMP/tool-skips.log"
  _ts_mods=""
  for m in "$REPO_DIR"/scripts/tests/[1-9]*.sh; do
    [[ "$m" == "${BASH_SOURCE[0]}" ]] && continue
    grep -qE 'command -v (lefthook|gitleaks)' "$m" && _ts_mods="$_ts_mods $(basename "$m")"
  done
  # shellcheck disable=SC2329  # invoked by the nested suite through export -f
  command() { [[ "${1:-}" == -v && ( "${2:-}" == gitleaks || "${2:-}" == lefthook ) ]] && return 1; builtin command "$@"; }
  _ts_rc=0
  ( export -f command; FLOWKIT_TOOLS_HIDDEN=1 FLOWKIT_TEST_MODULES="$_ts_mods" bash "$REPO_DIR/scripts/test-hooks.sh" ) > "$_ts_log" 2>&1 < /dev/null || _ts_rc=$?
  unset -f command
  _ts_err="$(grep -E 'unbound variable|command not found|syntax error' "$_ts_log")"
  if [[ "$_ts_rc" -eq 0 && -z "$_ts_err" ]] && grep -qE '^test-hooks: [0-9]+ passed, 0 failed' "$_ts_log"; then
    ok "tool skips: lefthook/gitleaks modules ($(echo "$_ts_mods" | wc -w | tr -d ' ')) run to the verdict with both hidden"
  else
    nope "tool skips: the subset breaks when lefthook/gitleaks are missing (see $_ts_log)"
    [[ -z "$_ts_err" ]] || printf '%s\n' "$_ts_err" | sed 's/^/    /'
  fi
fi
