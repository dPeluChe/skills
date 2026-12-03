#!/usr/bin/env bash
# flowkit gate: the repo's gates as ONE command, for every place git hooks do not
# run (Claude Code's /ship watch pushes with hooks off, CI, a GUI client).
# Standalone on purpose: CI checks this repo out and runs it without install.sh.
set -uo pipefail

usage() {
  cat <<'EOF'
usage: flowkit gate [--range <rev-range>] [--base <rev>] [--full] [--proofs] [--secrets-only] [repo-dir]

  Scans the commits in <rev-range> for secrets (gitleaks) and runs, from the repo's
  '## preship config' block of CLAUDE.md: lint, typecheck, then each `checks:` entry.
  --range         commits to scan (default: <merge-base with the default branch>..HEAD)
  --full          also run build:, test: and the required_proofs
  --proofs        run the required_proofs whose `when` glob matches a changed file
                  (the range plus the working tree); implied by --full
  --secrets-only  skip the config commands (CI jobs without the toolchain)
  --base          CI: the gate's config, gitleaks baseline and .gitleaksignore come from
                  <rev> (the PR base), not from the tree under test. A change that edits or
                  drops a lint/typecheck/build/test/checks/required_proofs entry fails the
                  gate and needs human review; entries only added run as declared.
Every step runs even after a failure, so one run shows every red.
Exit 0 = every gate green; 1 = a gate failed; 2 = usage error.
EOF
}

RANGE="" BASE_REV="" FULL=0 PROOFS=0 SECRETS_ONLY=0 TARGET="."
while [[ $# -gt 0 ]]; do
  case "$1" in
    --range) RANGE="${2:?--range needs a value}"; shift 2 ;;
    --base) BASE_REV="${2:?--base needs a value}"; shift 2 ;;
    --full) FULL=1; PROOFS=1; shift ;;
    --proofs) PROOFS=1; shift ;;
    --secrets-only) SECRETS_ONLY=1; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "x gate: unknown option $1" >&2; usage >&2; exit 2 ;;
    *) TARGET="$1"; shift ;;
  esac
done

SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$TARGET" || { echo "x gate: no such dir $TARGET" >&2; exit 2; }
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "x gate: not a git repo" >&2; exit 2; }
cd "$ROOT" || exit 2

# same parser and gitleaks lookup as the hooks
FK_LIB_DIR="$SELF_DIR/../.lefthook/lib"
# shellcheck source=.lefthook/lib/common.sh
. "$FK_LIB_DIR/common.sh"

default_range() {
  local def base
  def="$(fk_default_branch)" || return 1
  base="$(git merge-base HEAD "$def" 2>/dev/null)" || return 1
  [[ "$base" == "$(git rev-parse HEAD)" ]] && return 1
  printf '%s..HEAD\n' "$(git rev-parse --short "$base")"
}

FAILED=0
report() { # $1 = ok|x|-, rest = message
  local mark="$1"; shift
  echo "$mark $*"
  [[ "$mark" == "x" ]] && FAILED=1
  return 0
}

if [[ -z "$RANGE" ]]; then
  RANGE="$(default_range)" || RANGE=""
fi

if [[ -n "$BASE_REV" ]]; then
  git rev-parse --verify --quiet "$BASE_REV^{commit}" >/dev/null \
    || { echo "x gate: --base $BASE_REV is not a commit in this clone (fetch-depth: 0?)" >&2; exit 2; }
  GATE_TMP="$(mktemp -d)"; trap 'rm -rf "$GATE_TMP"' EXIT
  # a PR must not grandfather its own leak: baseline and ignore file from the base
  export FK_GITLEAKS_BASELINE="$GATE_TMP/baseline.json" FK_GITLEAKS_IGNORE="$GATE_TMP/ignore"
  mkdir -p "$FK_GITLEAKS_IGNORE"
  git show "$BASE_REV:.gitleaks-baseline.json" > "$FK_GITLEAKS_BASELINE" 2>/dev/null || rm -f "$FK_GITLEAKS_BASELINE"
  git show "$BASE_REV:.gitleaksignore" > "$FK_GITLEAKS_IGNORE/.gitleaksignore" 2>/dev/null \
    || rm -f "$FK_GITLEAKS_IGNORE/.gitleaksignore"
fi
echo "-- flowkit gate ($(basename "$ROOT"))${RANGE:+ range $RANGE}"

if ! command -v gitleaks >/dev/null 2>&1; then
  report x "secrets: gitleaks not installed -- the scan did not run"
elif [[ -z "$RANGE" ]]; then
  report - "secrets: no commits ahead of the default branch -- nothing to scan"
else
  if out="$(fk_gitleaks git --redact --no-banner --verbose --log-opts="$RANGE" 2>&1)"; then
    report ok "secrets: no leaks in $RANGE"
  else
    printf '%s\n' "$out" | grep -E '^(RuleID|File|Line|Commit):' | sed 's/^/    /' | head -20
    report x "secrets: leaks found in $RANGE (rotate, then rewrite or annotate)"
  fi
fi

run_cmd() { # $1 = label, $2 = command
  local out
  if out="$( (eval "$2") 2>&1 )"; then
    report ok "$1: $2"
  else
    printf '%s\n' "$out" | tail -15 | sed 's/^/    /'
    report x "$1: $2"
  fi
}

CFG=""
cfg() { printf '%s\n' "$CFG"; }

run_key() { # $1 = config key
  local cmd
  cmd="$(cfg | fk_yaml_get "$1")"
  if [[ -z "$cmd" ]]; then report - "$1: not declared in the preship config"
  else run_cmd "$1" "$cmd"; fi
}

yaml_unquote() { # a quoted value ends at its closing quote; only an unquoted one loses " # comment"
  awk -v sq="'" '{
    s = $0; sub(/^[ \t]+/, "", s); q = substr(s, 1, 1)
    if ((q == "\"" || q == sq) && (e = index(substr(s, 2), q))) { print substr(s, 2, e - 1); next }
    sub(/[ \t]#.*$/, "", s); sub(/[ \t]+$/, "", s); print s }'
}

config_list() { # $1 = key; items of a "key:\n  - item" list, one per line
  cfg | awk -v k="$1" '
    $0 ~ "^" k ":[ \t]*(#.*)?$" { inb = 1; next }
    inb && /^[^ \t#-]/ { inb = 0 }
    inb && /^[ \t]*-[ \t]+/ { sub(/^[ \t]*-[ \t]+/, ""); print }' | yaml_unquote
}

config_proofs() { # required_proofs items -> "when<US>run" (a missing when = always)
  # US (\037), not TAB: read collapses a leading whitespace IFS, losing an empty when
  cfg | awk '
    function flush() { if (run != "" || when != "") printf "%s\037%s\n", when, run; when = ""; run = "" }
    function val(s) { sub(/^[^:]*:[ \t]*/, "", s); return s }
    /^required_proofs:[ \t]*(#.*)?$/ { inb = 1; next }
    inb && /^[^ \t#-]/ { inb = 0; flush() }
    !inb { next }
    /^[ \t]*-[ \t]/ { flush(); sub(/-[ \t]+/, "") }
    /^[ \t]*when:/ { when = val($0) }
    /^[ \t]*run:/ { run = val($0) }
    END { flush() }' | while IFS=$'\037' read -r w r; do
      printf '%s\037%s\n' "$(printf '%s' "$w" | yaml_unquote)" "$(printf '%s' "$r" | yaml_unquote)"
    done
}

expand_braces() { # $1 = glob; one alternative per line ("a/{b*,c}" -> a/b*, a/c), nesting ok
  local g="$1" pre body post depth i ch start alt
  [[ "$g" != *"{"* ]] && { printf '%s\n' "$g"; return; }
  pre="${g%%\{*}"; body="${g#*\{}"; depth=1; start=0
  for (( i = 0; i < ${#body}; i++ )); do
    ch="${body:i:1}"
    [[ "$ch" == "{" ]] && depth=$((depth + 1))
    [[ "$ch" == "}" ]] && { depth=$((depth - 1)); [[ "$depth" == 0 ]] && break; }
  done
  [[ "$depth" != 0 ]] && { printf '%s\n' "$g"; return; }
  post="${body:i+1}"; body="${body:0:i}"
  depth=0; start=0
  for (( i = 0; i <= ${#body}; i++ )); do
    ch="${body:i:1}"
    if [[ $i -eq ${#body} || ( "$ch" == "," && $depth -eq 0 ) ]]; then
      alt="${body:start:i-start}"; start=$((i + 1))
      expand_braces "$pre$alt$post"
    elif [[ "$ch" == "{" ]]; then depth=$((depth + 1))
    elif [[ "$ch" == "}" ]]; then depth=$((depth - 1))
    fi
  done
}

glob_hits() { # $1 = when glob, stdin = files; prints the first matching file
  local -a alts=(); local a f
  # bash == needs a literal / around **, so "a/**/b" also tries "a/b" (depth 0)
  while IFS= read -r a; do
    a="${a#./}"; alts+=("$a")
    [[ "$a" == *"**/"* ]] && alts+=("${a//\*\*\//}")
  done < <(expand_braces "$1")
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    for a in "${alts[@]}"; do
      # shellcheck disable=SC2053  # $a is a glob on purpose
      [[ "$f" == $a ]] && { printf '%s\n' "$f"; return 0; }
    done
  done
  return 1
}

changed_files() { # the range plus staged, unstaged and untracked (a ship commits those too)
  { [[ -n "$RANGE" ]] && git -c core.quotePath=false diff --name-only "$RANGE" 2>/dev/null
    git -c core.quotePath=false diff --name-only HEAD 2>/dev/null
    git -c core.quotePath=false ls-files --others --exclude-standard 2>/dev/null; } | sort -u
}

run_proofs() {
  local proofs files w r hit
  proofs="$(config_proofs)"
  [[ -z "$proofs" ]] && { report - "proofs: no required_proofs declared"; return 0; }
  files="$(changed_files)"
  while IFS=$'\037' read -r w r; do
    [[ -z "$w$r" ]] && continue
    [[ -z "$r" ]] && { report x "proof ($w): no run: command (typo in the key?)"; continue; }
    if [[ -z "$w" ]]; then hit="always"
    else hit="$(glob_hits "$w" <<<"$files")"; fi
    if [[ -z "$hit" ]]; then report - "proof ($w): no changed file matches, not required"
    else run_cmd "proof (${w:-always})" "$r"; fi
  done <<<"$proofs"
}

gate_entries() { # $CFG -> one "key: value" line per gate entry (list items one per line)
  local k v
  for k in lint typecheck build test; do
    v="$(cfg | fk_yaml_get "$k")"
    [[ -n "$v" ]] && printf '%s: %s\n' "$k" "$v"
  done
  config_list checks | sed 's/^/checks: - /'
  config_proofs | awk -F '\037' '{ printf "required_proofs: when=%s run=%s\n", $1, $2 }'
}

sorted() { printf '%s\n' "$1" | grep -v '^$' | sort -u; }

pick_config() { # sets CFG and CFG_TEXT; under --base, the PR may add entries, never edit or drop one
  local head_txt base_txt base_e head_e gone added
  head_txt="$(cat CLAUDE.md 2>/dev/null)"
  CFG_TEXT="$head_txt"; CFG="$(printf '%s\n' "$head_txt" | fk_config_filter)"
  [[ -z "$BASE_REV" ]] && return 0
  base_txt="$(git show "$BASE_REV:CLAUDE.md" 2>/dev/null)"
  head_e="$(gate_entries)"
  base_e="$(CFG="$(printf '%s\n' "$base_txt" | fk_config_filter)" gate_entries)"
  gone="$(comm -23 <(sorted "$base_e") <(sorted "$head_e"))"
  added="$(comm -13 <(sorted "$base_e") <(sorted "$head_e"))"
  if [[ -n "$gone" ]]; then
    printf '%s\n' "$gone" | sed 's/^/    - base:    /'
    [[ -n "$added" ]] && printf '%s\n' "$added" | sed 's/^/    + this PR: /'
    report x "config: this change edits or drops the gate's own entries in CLAUDE.md; the base's config ran instead. A human reviews the change and merges it past this check (see docs/GUIDES/HOOKS.md)"
    CFG_TEXT="$base_txt"; CFG="$(printf '%s\n' "$base_txt" | fk_config_filter)"
  elif [[ -n "$added" ]]; then
    report - "config: this change only adds gate entries (they run below): $(printf '%s\n' "$added" | tr '\n' ';' | sed 's/;$//')"
  fi
}

if [[ "$SECRETS_ONLY" == 0 ]]; then
  pick_config
  if ! printf '%s\n' "$CFG_TEXT" | tr -d '\r' | grep -qE '^## (pre)?ship config$'; then
    report - "config: no '## preship config' block in CLAUDE.md -- only the secret scan ran"
  else
    run_key lint
    run_key typecheck
    while IFS= read -r c; do
      [[ -n "$c" ]] && run_cmd check "$c"
    done < <(config_list checks)
    if [[ "$FULL" == 1 ]]; then
      run_key build
      run_key test
    fi
    [[ "$PROOFS" == 1 ]] && run_proofs
  fi
fi

if [[ "$FAILED" == 0 ]]; then echo "-- gate: PASS"; else echo "-- gate: FAIL"; fi
exit "$FAILED"
