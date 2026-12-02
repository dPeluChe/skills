# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# floor-guard: does THIS branch lower the bar? Scans the diff against the default
# branch (working tree included) for the quiet ways a gate gets weaker: new
# suppressions, skipped or focused tests, deleted tests, lost assertions, lowered
# thresholds, softened CI. Exit 0 clean, 1 findings, 2 could not run.
# Untracked files are not in the diff until `git add`ed.
# Exceptions: .floor-guard-allow, one per line: <path-glob> <kind|*> <YYYY-MM-DD> <reason>.
# An expired or reasonless exception does not apply (an exception without an end
# date is a rule nobody decided).

FG_TEST_PATH='(^|/)(__tests__|tests?|spec|e2e)/|\.(test|spec)\.[a-z]+$|_test\.(go|py|rs)$|(^|/)test_[^/]*\.py$'

_fg_scan() { # $1 = merge-base; prints "kind<TAB>file:line<TAB>text"
  git diff -U0 --no-color --no-ext-diff "$1" -- . 2>/dev/null | awk -v testre="$FG_TEST_PATH" '
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return substr(s, 1, 120) }
    function emit(kind, text) { printf "%s\t%s:%d\t%s\n", kind, file, ln, trim(text) }
    function lvl(v) { return (v ~ /error|2/) ? 2 : (v ~ /warn|1/) ? 1 : 0 }
    function cfg(f) { return f ~ /(eslint|jest|vitest|vite|tsconfig|pyproject|setup\.cfg|nycrc|codecov|coveragerc|package\.json|CLAUDE\.md|Makefile|\.ya?ml$|\.toml$)/ }
    function numkey(s,   k) { # "lines: 80" -> key "lines", number in NUMV
      if (!match(s, /[0-9]+(\.[0-9]+)?/)) return ""
      NUMV = substr(s, RSTART, RLENGTH) + 0
      k = substr(s, 1, RSTART - 1); gsub(/[ \t"\x27:=,{\[-]+/, " ", k); return trim(k)
    }
    function rulekey(s) { # "\"no-console\": \"error\"" -> rule name, level in LVLV
      if (!match(s, /["\x27][@a-z0-9\/_-]+["\x27][ \t]*:[ \t]*\[?[ \t]*["\x27]?(error|warn|off|[012])/)) return ""
      LVLV = lvl(substr(s, RSTART, RLENGTH)); s = substr(s, RSTART + 1)
      return substr(s, 1, match(s, /["\x27]/) - 1)
    }
    function flush(  f) {
      for (f in lost) if (lost[f] >= 3) printf "assertions-lost\t%s\tnet %d assertion lines removed\n", f, lost[f]
      delete lost
    }
    /^\+\+\+ / { file = substr($0, 7); if (file == "/dev/null") file = ""; next }
    /^--- /    { next }
    /^@@/      { split($3, a, ","); ln = substr(a[1], 2) + 0; next }
    file == "" { next }
    /^-/ {
      s = substr($0, 2)
      if (cfg(file)) {
        k = numkey(s); if (k != "") oldnum[file, k] = NUMV
        r = rulekey(s); if (r != "") oldlvl[file, r] = LVLV
      }
      if (file ~ testre && s ~ /(expect\(|assert|\.should|t\.(Error|Fatal)|require\.)/) lost[file]++
      next
    }
    /^\+/ {
      s = substr($0, 2)
      if (s ~ /eslint-disable|@ts-ignore|@ts-nocheck|@ts-expect-error|# *noqa|# *type: *ignore|#!?\[allow\(|\/\/ *nolint|@SuppressWarnings|pylint: *disable|rubocop: *disable|biome-ignore|istanbul ignore|c8 ignore|pragma: no cover/)
        emit((s ~ / -- |reason:/) ? "suppression-reasoned" : "suppression", s)
      if (file ~ /\.tsx?$/ && file !~ /\.d\.ts$/ && s ~ /(:[ \t]*any([^A-Za-z0-9_]|$)|[^A-Za-z0-9_]as any([^A-Za-z0-9_]|$)|<any>|any\[\])/)
        emit("any", s)
      if (s ~ /\.(skip|only)\(|(^|[^A-Za-z0-9_.])(xit|xdescribe|xtest|fit|fdescribe)\(|@pytest\.mark\.(skip|xfail)|@unittest\.skip|#\[ignore\]|t\.Skip\(|@Disabled|test\.todo\(/)
        emit("test-skipped", s)
      if (file ~ testre && s ~ /(expect\(|assert|\.should|t\.(Error|Fatal)|require\.)/) lost[file]--
      if (cfg(file)) {
        k = numkey(s)
        if (k != "" && ((file, k) in oldnum)) {
          if ((k ~ /max/ && NUMV > oldnum[file, k]) || (k !~ /max/ && NUMV < oldnum[file, k]))
            emit("threshold", s " (was " oldnum[file, k] ")")
        }
        r = rulekey(s)
        if (r != "" && ((file, r) in oldlvl) && LVLV < oldlvl[file, r]) emit("rule-weakened", s)
        if (s ~ /"(strict|noImplicitAny|strictNullChecks)"[ \t]*:[ \t]*false/) emit("loosened", s)
        if (s ~ /continue-on-error:[ \t]*true|\|\| *true|--passWithNoTests|--max-warnings[= ]*-1/) emit("gate-softened", s)
      }
      ln++; next
    }
    END { flush() }'
}

_fg_allowed() { # $1 kind, $2 file:line, $3 allow file; 0 = an unexpired exception covers it
  local kind="$1" path="${2%:*}" glob k until reason today
  [[ -f "$3" ]] || return 1
  today="$(date +%Y-%m-%d)"
  while read -r glob k until reason; do
    [[ -z "$glob" || "$glob" == \#* || -z "$reason" ]] && continue
    [[ "$until" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ && ! "$until" < "$today" ]] || continue
    [[ "$k" == "*" || "$k" == "$kind" ]] || continue
    # shellcheck disable=SC2053  # glob match on purpose
    [[ "$path" == $glob ]] && return 0
  done < "$3"
  return 1
}

run_floor_guard() {
  local target="${1:-.}" base="${FG_BASE:-}"
  target="$(cd "$target" 2>/dev/null && pwd)" || { echo "x floor-guard: not a directory: ${1:-.}" >&2; exit 2; }
  cd "$target" || exit 2
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "x floor-guard: not a git repo: $target" >&2; exit 2; }
  [[ -n "$base" ]] || base="$(fk_default_branch)" || { echo "x floor-guard: no default branch found; pass --base <ref>" >&2; exit 2; }
  local mb; mb="$(git merge-base "$base" HEAD 2>/dev/null)" || { echo "x floor-guard: no merge-base with $base" >&2; exit 2; }
  echo "-- floor-guard ($target vs $base @ ${mb:0:7}, working tree included)"

  local findings="" allowed=0 kind loc text f
  while IFS=$'\t' read -r kind loc text; do
    [[ -z "$kind" ]] && continue
    if _fg_allowed "$kind" "$loc" .floor-guard-allow; then allowed=$((allowed + 1)); continue; fi
    findings+="$kind	$loc	$text"$'\n'
  done < <(_fg_scan "$mb")
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    printf '%s\n' "$f" | grep -qE "$FG_TEST_PATH" || continue
    _fg_allowed test-deleted "$f:0" .floor-guard-allow && { allowed=$((allowed + 1)); continue; }
    findings+="test-deleted	$f	whole test file removed"$'\n'
  done < <(git diff --name-only --diff-filter=D "$mb" -- . 2>/dev/null)

  local strict info note=""
  strict="$(printf '%s' "$findings" | grep -cv '^suppression-reasoned' || true)"
  info="$(printf '%s' "$findings" | grep -c '^suppression-reasoned' || true)"
  [[ "$info" -gt 0 ]] && note=" ($info reasoned suppression(s) listed for review)"
  if [[ -n "$findings" ]]; then
    printf '%s' "$findings" | sort | while IFS=$'\t' read -r kind loc text; do
      printf '  %s %-20s %s  %s\n' "$([[ $kind == suppression-reasoned ]] && echo '·' || echo '!')" "$kind" "$loc" "$text"
    done
  fi
  [[ "$allowed" -gt 0 ]] && echo "  · $allowed finding(s) covered by unexpired entries in .floor-guard-allow"
  echo "--"
  if [[ "$strict" -gt 0 ]]; then
    echo "FLOOR: $strict change(s) lower the bar$note."
    echo "  Fix them, or add a dated exception with a reason to .floor-guard-allow."
    exit 1
  fi
  echo "ok floor-guard: nothing in this diff lowers the bar$note"
  exit 0
}
