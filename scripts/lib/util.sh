# shellcheck shell=bash
# shellcheck disable=SC2154,SC2034  # globals come from install.sh; constants are consumed by sibling modules
# ── util: output helpers, versions, constants, shared git plumbing ─────────
# Sourced by scripts/install.sh (the entrypoint); never executed directly.

note() { echo "$@"; }
# bad() also collects the line so the summary repeats each problem next to the count
PROBLEM_LINES=""
bad()  { echo "x $*"; PROBLEMS=$((PROBLEMS + 1)); PROBLEM_LINES+="    x $*"$'\n'; }
problem_summary() { # "N problem(s) found" + each problem repeated next to it
  echo "-- $PROBLEMS problem(s) found"
  [[ -n "${PROBLEM_LINES:-}" ]] && printf '%s' "$PROBLEM_LINES"
}

flowkit_version() { # prints "flowkit <VERSION> (<short sha>)"
  local v sha
  v="$(cat "$REPO_DIR/VERSION" 2>/dev/null || echo 0.0.0)"
  sha="$(git -C "$REPO_DIR" rev-parse --short HEAD 2>/dev/null || echo unknown)"
  printf 'flowkit %s (%s)\n' "$v" "$sha"
}

# a fixture or a build output is nobody's source: loc-health and ui-scan leave it out
FK_DATA_DIRS='(^|/)(__)?fixtures?(__)?/|(^|/)testdata/|(^|/)target/(debug|release|doc|package)/'

REMOTE_URL="${REMOTE_URL:-https://github.com/dPeluChe/skills}"
# offline fallback for hooks-v* tags (the remote is asked first); the suite points it at its offline remote
HOOKS_TAG_SRC="${HOOKS_TAG_SRC:-$REPO_DIR}"
MIN_LEFTHOOK="$(sed -n 's/^min_version:[[:space:]]*//p' "$REPO_DIR/hooks/lefthook-base.yml" 2>/dev/null)"
MIN_LEFTHOOK="${MIN_LEFTHOOK:-2.0.5}"
MIN_GITLEAKS="8.19"   # 'gitleaks git' needs it

die() { echo "x $*" >&2; exit 1; }
_need_val() { # $1 tool, $2 flag, $3 its value: a missing value or another flag is a usage error
  [[ $# -ge 3 && "$3" != -?* ]] || { echo "x $1: $2 needs a value" >&2; return 2; }
}

fk_table() { # TSV on stdin -> aligned columns, $1 = left margin; `column` is missing on minimal Linux
  # every awk counts bytes under C; minus UTF-8 continuation bytes = characters, so icons (✓) align
  # env, not a bare LC_ALL= prefix: Homebrew bash can segfault restoring its locale (#337)
  # shellcheck disable=SC2016
  env LC_ALL=C awk -F'\t' -v pad="${1:-}" '
    function wd(x,  t) { t = x; return length(x) - gsub(/[\200-\277]/, "", t) }
    { n[NR] = NF; for (i = 1; i <= NF; i++) { c[NR, i] = $i; if (wd($i) > w[i]) w[i] = wd($i) } }
    END { for (r = 1; r <= NR; r++) { line = pad
            for (i = 1; i <= n[r]; i++) { line = line c[r, i]
              if (i < n[r]) { for (k = wd(c[r, i]); k < w[i] + 2; k++) line = line " " } }
            print line } }'
}

# Actionable follow-ups collected while wiring one repo; printed at the end of
# that repo's section as a copy-paste block for the human's agent.
AGENT_ACTIONS=""
agent_action() { AGENT_ACTIONS="${AGENT_ACTIONS}$*"$'\n'; }
print_agent_actions() {
  [[ -n "$AGENT_ACTIONS" ]] || return 0
  echo ""
  echo "---- copy below to your agent ----"
  printf '%s' "$AGENT_ACTIONS"
  echo "For context on this tooling run \`flowkit about\` -- if flowkit is not on PATH, read \`lefthook.yml\` + the \`## preship config\` block in CLAUDE.md + hooks/lefthook-base.yml in the skills repo."
  echo "---- end ----"
}

is_version() { [[ "$1" =~ ^[0-9]+(\.[0-9]+)*$ ]]; }

# ver_ge <have> <need> -- numeric dotted-version compare
ver_ge() {
  is_version "$1" && is_version "$2" || return 1
  [[ "$(printf '%s\n%s\n' "$2" "$1" | sort -t. -k1,1n -k2,2n -k3,3n | head -1)" == "$2" ]]
}

tool_version() { # $1 = tool; prints its dotted version (empty if unknown)
  "$1" version 2>/dev/null | grep -Eo '[0-9]+(\.[0-9]+)+' | head -1
}

effective_hooks_dir() { # $1 = target repo; ABSOLUTE dir git actually consults
  # for hooks: core.hooksPath (local wins over global) or .git/hooks.
  local target="$1" hp
  hp="$(git -C "$target" config core.hooksPath 2>/dev/null || true)"
  if [[ -z "$hp" ]]; then
    printf '%s/hooks\n' "$(git -C "$target" rev-parse --absolute-git-dir)"
    return 0
  fi
  hp="${hp/#\~/$HOME}"
  case "$hp" in
    /*) printf '%s\n' "$hp" ;;
    *)  printf '%s/%s\n' "$target" "$hp" ;;
  esac
}

repo_worktrees() { # $1 = repo; every worktree path, the main checkout first
  git -C "$1" worktree list --porcelain | sed -n 's/^worktree //p'
}

exclude_add() { # $1 = target repo, $2 = exact line for .git/info/exclude
  local ex
  ex="$(git -C "$1" rev-parse --absolute-git-dir)/info/exclude"
  mkdir -p "$(dirname "$ex")"
  grep -qxF "$2" "$ex" 2>/dev/null || printf '%s\n' "$2" >> "$ex"
}

exclude_remove() { # $1 = target repo, $2 = exact line; 0 only if it was removed
  local ex tmp
  ex="$(git -C "$1" rev-parse --absolute-git-dir)/info/exclude"
  { [[ -f "$ex" ]] && grep -qxF "$2" "$ex"; } || return 1
  tmp="$(mktemp)"
  grep -vxF "$2" "$ex" > "$tmp" || true
  mv "$tmp" "$ex"
}
