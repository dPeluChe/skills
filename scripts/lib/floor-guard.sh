# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# floor-guard: does THIS branch lower the bar? Scans the diff against the default
# branch (working tree included) for the quiet ways a gate gets weaker: new
# suppressions, skipped or focused tests, deleted tests, lost assertions, lowered
# thresholds, softened CI, a ship-config gate entry edited or dropped. Exit 0 clean, 1 findings, 2 could not run.
# New files count before `git add` too; only untracked files over 1 MB are left out, and the report says so.
# Exceptions: .floor-guard-allow, one per line: <path-glob> <kind|*> <YYYY-MM-DD> <reason>.
# An expired or reasonless exception does not apply (an exception without an end
# date is a rule nobody decided).

# shellcheck source=scripts/lib/gate-config.sh
source "${BASH_SOURCE[0]%/*}/gate-config.sh"

FG_TEST_PATH='(^|/)(__tests__|tests?|spec|e2e)/|\.(test|spec)\.[a-z]+$|_test\.(go|py|rs)$|(^|/)test_[^/]*\.py$'
FG_DOC_PATH='\.(md|mdx|markdown|rst|adoc|txt)$'

_fg_scan() { # $1 = merge-base; prints "kind<TAB>file:line<TAB>text"; non-zero if git or awk failed
  set -o pipefail
  git -c core.quotePath=false diff -U0 --no-color --no-ext-diff "$1" -- . 2>/dev/null \
    | awk -v testre="$FG_TEST_PATH" -v docre="$FG_DOC_PATH" '
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return substr(s, 1, 120) }
    function emit(kind, text, at) { printf "%s\t%s:%d\t%s\n", kind, file, at, trim(text) }
    function lvl(v) { return (v ~ /error|2/) ? 2 : (v ~ /warn|1/) ? 1 : 0 }
    function cfg(f) { return f ~ /(eslint|jest|vitest|vite|tsconfig|pyproject|setup\.cfg|nycrc|codecov|coveragerc|package\.json|CLAUDE\.md|Makefile|\.ya?ml$|\.toml$)/ }
    # Only named thresholds compare: a port, timeout or version going down is not a lower bar.
    # dir 1 = higher is stricter (coverage), -1 = lower is stricter (max, limit, budget)
    function numkey(s,   k, lk) {
      if (!match(s, /[0-9]+(\.[0-9]+)?/)) return ""
      NUMV = substr(s, RSTART, RLENGTH) + 0
      k = substr(s, 1, RSTART - 1); gsub(/[ \t"\x27:=,{\[-]+/, " ", k); k = trim(k); lk = tolower(k)
      if (lk ~ /(max|limit|budget|cap|complexity|depth|warnings)/) DIRV = -1
      else if (lk ~ /(lines|branches|functions|statements|coverage|threshold|min[_ -]?cov|pass[_ -]?rate|score|fail[_ -]?under)/) DIRV = 1
      else return ""
      return k
    }
    function rulekey(s,   name, val) { # "no-console": "error", eqeqeq: ["warn", {...}] -> name, level in LVLV
      if (!match(s, /["\x27]?[@A-Za-z0-9\/_-]+["\x27]?[ \t]*:[ \t]*\[?[ \t]*["\x27]?(error|warn|off|[012])["\x27]?[ \t]*([,\]].*)?$/)) return ""
      s = substr(s, RSTART, RLENGTH)
      name = substr(s, 1, index(s, ":") - 1); gsub(/["\x27 \t]/, "", name)
      val = substr(s, index(s, ":") + 1); sub(/[,\]].*$/, "", val)
      LVLV = lvl(val); return name
    }
    function endhunk(  k) { # pairs live inside one hunk: the same key in another block never matches
      if (maxw_del && !maxw_add) emit("gate-softened", "--max-warnings removed", hstart)
      delete oldnum; delete oldlvl; maxw_del = 0; maxw_add = 0
    }
    function flush(  f) {
      for (f in lost) if (lost[f] >= 3) printf "assertions-lost\t%s\tnet %d assertion lines removed\n", f, lost[f]
      delete lost
    }
    /^\+\+\+ / { endhunk(); file = ($0 == "+++ /dev/null") ? "" : substr($0, 7)
                 sub(/\t$/, "", file) # git ends a name with spaces in a tab
                 isdoc = (file ~ docre); if (isdoc && !cfg(file)) file = ""; next }
    /^--- /    { next }
    /^@@/      { endhunk(); split($3, a, ","); ln = substr(a[1], 2) + 0; hstart = ln; next }
    file == "" { next }
    /^-/ {
      s = substr($0, 2)
      if (cfg(file)) {
        k = numkey(s); if (k != "") oldnum[k] = NUMV
        r = rulekey(s); if (r != "") oldlvl[r] = LVLV
        if (s ~ /--max-warnings[= ]*0/) maxw_del = 1
      }
      if (file ~ testre && s ~ /(expect\(|assert|\.should|t\.(Error|Fatal)|require\.)/) lost[file]++
      next
    }
    /^\+/ {
      s = substr($0, 2)
      if (!isdoc && s ~ /eslint-disable|@ts-ignore|@ts-nocheck|@ts-expect-error|# *noqa|# *type: *ignore|#!?\[allow\(|\/\/ *nolint|@SuppressWarnings|pylint: *disable|rubocop: *disable|biome-ignore|istanbul ignore|c8 ignore|pragma: no cover|shellcheck disable=/)
        emit((s ~ / -- [^ \t]|reason:[ \t]*[^ \t]|disable=[A-Z0-9,]+[ \t]+#[ \t]*[^ \t]/) ? "suppression-reasoned" : "suppression", s, ln)
      if (file ~ /\.tsx?$/ && file !~ /\.d\.ts$/ && s ~ /(:[ \t]*any([^A-Za-z0-9_]|$)|[^A-Za-z0-9_]as any([^A-Za-z0-9_]|$)|<any>|any\[\])/)
        emit("any", s, ln)
      if (!isdoc && ((file ~ testre && s ~ /\.(skip|only)\(|(^|[^A-Za-z0-9_.])(xit|xdescribe|xtest|fit|fdescribe)\(|t\.Skip\(|test\.todo\(/) \
          || s ~ /(describe|it|test|context|suite)\.(skip|only)\(|@pytest\.mark\.(skip|xfail)|@unittest\.skip|#\[ignore\]|@Disabled/))
        emit("test-skipped", s, ln)
      if (file ~ testre && s ~ /(expect\(|assert|\.should|t\.(Error|Fatal)|require\.)/) lost[file]--
      if (cfg(file)) {
        k = numkey(s)
        if (k != "" && (k in oldnum) && ((DIRV == 1 && NUMV < oldnum[k]) || (DIRV == -1 && NUMV > oldnum[k])))
          emit("threshold", s " (was " oldnum[k] ")", ln)
        r = rulekey(s)
        if (r != "" && (r in oldlvl) && LVLV < oldlvl[r]) emit("rule-weakened", s, ln)
        if (s ~ /"(strict|noImplicitAny|strictNullChecks)"[ \t]*:[ \t]*false/) emit("loosened", s, ln)
        if (s ~ /--max-warnings[= ]*0/) maxw_add = 1
      }
      # `|| true` is idiom inside scripts (grep -c); it softens a gate only in CI and task configs
      if ((cfg(file) && s ~ /continue-on-error:[ \t]*true|\|\| *true|--passWithNoTests|--max-warnings[= ]*-1/) \
          || ((cfg(file) || file ~ /\.(sh|bash)$/) && s ~ /--no-verify|LEFTHOOK=0|HUSKY=0|hooksPath[= ]+\/dev\/null/))
        emit("gate-softened", s, ln)
      ln++; next
    }
    END { endhunk(); flush() }'
}

_fg_index() { # $1 = temp file: an index where new files show in the diff; prints how many were left out
  # intent-to-add in a copy: the repo's own index is never written
  # -p: a fresh mtime would hide a same-second edit from git's racy check
  cp -p "$(git rev-parse --git-path index)" "$1" || return 1
  git ls-files -oz --exclude-standard > "$1.all" || return 1
  perl -0ne 'chomp; lstat $_; print "$_\0" if -l _ || (-f _ && -s _ <= 1048576)' "$1.all" > "$1.new" || return 1
  GIT_INDEX_FILE="$1" git --literal-pathspecs add -N --pathspec-from-file="$1.new" --pathspec-file-nul 2>/dev/null || return 1
  # a nested repo is listed as "dir/": not a file of this one
  echo $(( $(tr '\n\0' ' \n' < "$1.all" | grep -cv '/$' || true) - $(tr -cd '\0' < "$1.new" | wc -c) ))
}

_fg_allowed() { # $1 kind, $2 file:line, $3 allow file; 0 = an unexpired exception covers it
  local kind="$1" path="${2%:*}" glob k until reason
  [[ -f "$3" ]] || return 1
  while read -r glob k until reason || [[ -n "$glob" ]]; do
    [[ -z "$glob" || "$glob" == \#* || -z "$reason" ]] && continue
    [[ "$until" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ && ! "$until" < "$FG_TODAY" ]] || continue
    [[ "$k" == "*" || "$k" == "$kind" ]] || continue
    # shellcheck disable=SC2053  # glob match on purpose
    [[ "$path" == $glob ]] && return 0
  done < "$3"
  return 1
}

_fg_expired() { # $1 allow file -> count of entries past their date (they no longer apply)
  [[ -f "$1" ]] || { echo 0; return; }
  awk -v today="$FG_TODAY" '!/^#/ && NF >= 4 && $3 ~ /^[0-9][0-9][0-9][0-9]-/ && $3 < today { n++ } END { print n + 0 }' "$1"
}

run_floor_guard() {
  local target="${1:-.}" base="${FG_BASE:-}"
  target="$(cd "$target" 2>/dev/null && pwd)" || { echo "x floor-guard: not a directory: ${1:-.}" >&2; exit 2; }
  cd "$target" || exit 2
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "x floor-guard: not a git repo: $target" >&2; exit 2; }
  cd "$(git rev-parse --show-toplevel)" || exit 2  # the question is about the branch, not a folder
  [[ -n "$base" ]] || base="$(fk_default_branch)" || { echo "x floor-guard: no default branch found; pass --base <ref>" >&2; exit 2; }
  local mb; mb="$(git merge-base "$base" HEAD 2>/dev/null)" || { echo "x floor-guard: no merge-base with $base" >&2; exit 2; }
  FG_TODAY="$(date +%Y-%m-%d)"
  echo "-- floor-guard ($target vs $base @ ${mb:0:7}, working tree included)"

  # a scanner that crashed prints nothing, and nothing reads as clean: fail loudly instead
  local scan findings="" allowed=0 kind loc text f idx left
  idx="$(mktemp -d)"
  if ! { left="$(_fg_index "$idx/index")" && scan="$(GIT_INDEX_FILE="$idx/index" _fg_scan "$mb")"; }; then
    rm -rf "$idx"; echo "x floor-guard: the diff scan failed; result unknown, not clean" >&2; exit 2
  fi
  rm -rf "$idx"
  while IFS=$'\t' read -r kind loc text; do
    [[ -z "$kind" ]] && continue
    if _fg_allowed "$kind" "$loc" .floor-guard-allow; then allowed=$((allowed + 1)); continue; fi
    findings+="$kind	$loc	$text"$'\n'
  done <<< "$scan"
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    grep -qE "$FG_TEST_PATH" <<<"$f" || continue
    _fg_allowed test-deleted "$f:0" .floor-guard-allow && { allowed=$((allowed + 1)); continue; }
    findings+="test-deleted	$f	whole test file removed"$'\n'
  done < <(git -c core.quotePath=false diff --name-only --diff-filter=D "$mb" -- . 2>/dev/null)
  local e
  while IFS= read -r e; do
    [[ -z "$e" ]] && continue
    _fg_allowed gate-config "CLAUDE.md:0" .floor-guard-allow && { allowed=$((allowed + 1)); continue; }
    findings+="gate-config	CLAUDE.md	$e (edited or dropped)"$'\n'
  done < <(gate_entries_dropped "$(git show "$mb:CLAUDE.md" 2>/dev/null | fk_config_filter | gate_entries)" \
             "$(fk_config_block . | gate_entries)")

  local strict info note="" expired
  strict="$(printf '%s' "$findings" | grep -cv '^suppression-reasoned' || true)"
  info="$(printf '%s' "$findings" | grep -c '^suppression-reasoned' || true)"
  [[ "$info" -gt 0 ]] && note=" ($info reasoned suppression(s) listed for review)"
  if [[ -n "$findings" ]]; then
    printf '%s' "$findings" | sort | while IFS=$'\t' read -r kind loc text; do
      printf '  %s %-20s %s  %s\n' "$([[ $kind == suppression-reasoned ]] && echo '·' || echo '!')" "$kind" "$loc" "$text"
    done
  fi
  [[ "$allowed" -gt 0 ]] && echo "  · $allowed finding(s) covered by unexpired entries in .floor-guard-allow"
  expired="$(_fg_expired .floor-guard-allow)"
  [[ "$expired" -gt 0 ]] && echo "  · $expired expired entry(ies) in .floor-guard-allow no longer apply: renew with a reason or delete"
  [[ "$left" -gt 0 ]] && echo "  · $left untracked file(s) not scanned (over 1 MB)"
  echo "--"
  if [[ "$strict" -gt 0 ]]; then
    echo "FLOOR: $strict change(s) lower the bar$note."
    echo "  Fix them, or add a dated exception with a reason to .floor-guard-allow."
    exit 1
  fi
  echo "ok floor-guard: nothing in this diff lowers the bar$note"
  exit 0
}
