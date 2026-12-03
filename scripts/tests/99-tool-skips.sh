# shellcheck shell=bash
# Blocks skipped when lefthook or gitleaks is missing must not take the rest of the suite down:
# a variable defined only inside a skipped block once crashed every module after it. The suite
# runs again, nested, with both tools hidden from 'command -v', and must reach its verdict line.
if [[ -z "${FLOWKIT_TOOLS_HIDDEN:-}" ]] && ! command -v lefthook >/dev/null 2>&1 && ! command -v gitleaks >/dev/null 2>&1; then
  echo "- skip: tool skips: lefthook and gitleaks already missing, the main run covered it"
elif [[ -z "${FLOWKIT_TOOLS_HIDDEN:-}" ]]; then
  _ts_log="$TMP/tool-skips.log"
  # shellcheck disable=SC2329  # invoked by the nested suite through export -f
  command() { [[ "${1:-}" == -v && ( "${2:-}" == gitleaks || "${2:-}" == lefthook ) ]] && return 1; builtin command "$@"; }
  _ts_rc=0
  ( export -f command; FLOWKIT_TOOLS_HIDDEN=1 bash "$REPO_DIR/scripts/test-hooks.sh" ) > "$_ts_log" 2>&1 < /dev/null || _ts_rc=$?
  unset -f command
  if [[ "$_ts_rc" -eq 0 ]] && grep -qE '^test-hooks: [0-9]+ passed, 0 failed' "$_ts_log" \
     && ! grep -qE 'unbound variable|command not found|syntax error' "$_ts_log"; then
    ok "tool skips: the suite runs to its verdict with lefthook and gitleaks hidden"
  else
    nope "tool skips: the suite breaks when lefthook/gitleaks are missing (see $_ts_log)"
  fi
fi
