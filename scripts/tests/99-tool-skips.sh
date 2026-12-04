# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/REPO_DIR come from 00-helpers.sh via the runner
# ── tool skips: blocks skipped when lefthook or gitleaks is missing must not take the
# rest of the suite down (a variable defined only inside a skipped block once crashed
# every module after it). The modules that look for either tool run again, nested,
# with both hidden from 'command -v', and must reach their verdict line ──

# The nested run sources only a subset, so shared state must live in 00-helpers.sh:
# a module reading a variable or calling a function that only another module sets
# would break there.
xm_defs() { # $1 = module -> variable names it sets, one per line
  local src; src="$(grep -v '^[[:space:]]*#' "$1")"
  { printf '%s\n' "$src" | grep -oE '(^|[[:space:];(&|])[A-Za-z_][A-Za-z0-9_]*\+?=' | sed -E 's/^[[:space:];(&|]//; s/\+?=$//'
    printf '%s\n' "$src" | grep -oE '(for|read|local|export|declare) [^;|&<>=]*' | tr ' ' '\n'
  } | grep -E '^[A-Za-z_][A-Za-z0-9_]*$' | sort -u
}
xm_refs() { grep -v '^[[:space:]]*#' "$1" | grep -oE '\$\{?[A-Za-z_][A-Za-z0-9_]*' | sed -E 's/^\$\{?//' | sort -u; }
xm_fns() { grep -oE '^[[:space:]]*[A-Za-z_][A-Za-z0-9_]*\(\)' "$1" | tr -d ' ()' | sort -u; }
if [[ -z "${FLOWKIT_TOOLS_HIDDEN:-}" ]]; then
  XM="$TMP/xmodule"; mkdir -p "$XM"; : > "$XM/all.defs"
  xm_defs "$REPO_DIR/scripts/tests/00-helpers.sh" > "$XM/helpers"
  xm_fns "$REPO_DIR/scripts/tests/00-helpers.sh" > "$XM/helpers.fn"
  for m in "$REPO_DIR"/scripts/tests/[1-9]*.sh; do
    mb="$(basename "$m")"
    xm_defs "$m" > "$XM/$mb.defs"; xm_fns "$m" > "$XM/$mb.fn"
    awk -v mb="$mb" '{ print $0 "\t" mb }' "$XM/$mb.defs" >> "$XM/all.defs"
  done
  # builtins and commands (the 'command' override below) are not module state
  for f in $(cat "$XM"/[0-9]*.fn | sort -u | comm -23 - "$XM/helpers.fn"); do
    [[ -n "$(bash --norc -c "type -t $f" 2>/dev/null)" ]] || echo "$f"
  done > "$XM/shared.fn"
  xm_fn_re="$(paste -sd'|' "$XM/shared.fn")"
  xm_bad=""
  for m in "$REPO_DIR"/scripts/tests/[1-9]*.sh; do
    mb="$(basename "$m")"
    xm_refs "$m" | comm -23 - "$XM/$mb.defs" | comm -23 - "$XM/helpers" > "$XM/cand"
    xm_bad="$xm_bad$(awk -F'\t' -v mb="$mb" 'NR == FNR { c[$1] = 1; next }
      $2 != mb && ($1 in c) { printf " %s:$%s(set in %s)", mb, $1, $2 }' "$XM/cand" "$XM/all.defs")"
    [[ -n "$xm_fn_re" ]] || continue
    for f in $(grep -v '^[[:space:]]*#' "$m" \
        | grep -oE "(^|[;&|(!{]|\\bif|\\bthen|\\bdo|\\belse|\\belif|\\\$\\()[[:space:]]*($xm_fn_re)([[:space:]]|\$|;|\\))" \
        | grep -oE "($xm_fn_re)" | sort -u | comm -23 - "$XM/$mb.fn"); do
      xm_bad="$xm_bad $mb:$f()"
    done
  done
  if [[ -z "$xm_bad" ]]; then
    ok "module state: no module reads a variable or calls a function set only by another module"
  else
    nope "module state: move these to 00-helpers.sh:$xm_bad"
  fi
fi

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
  if [[ "$_ts_rc" -eq 0 ]] && grep -qE '^test-hooks: [0-9]+ passed, 0 failed' "$_ts_log" \
     && ! grep -qE 'unbound variable|command not found|syntax error' "$_ts_log"; then
    ok "tool skips: lefthook/gitleaks modules ($(echo "$_ts_mods" | wc -w | tr -d ' ')) run to the verdict with both hidden"
  else
    nope "tool skips: the suite breaks when lefthook/gitleaks are missing (see $_ts_log)"
  fi
fi
