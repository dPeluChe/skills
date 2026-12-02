# shellcheck shell=sh
# The one copy of what the hooks, scripts/gate.sh, install.sh and secret-guard
# all need. POSIX sh (lefthook runs it); bash callers source it too.

# central config travels with this lib (same clone, two dirs up)
FK_LIB_DIR="${FK_LIB_DIR:-.}"
FK_CENTRAL_ROOT="$FK_LIB_DIR/../.."
# shellcheck disable=SC2034
FK_ENV_TEMPLATE_RE='\.env\.(example|ejemplo|sample|template|dist)$'
# shellcheck disable=SC2034  # consumed by the scripts that source this lib
# not code-to-split: lockfiles, minified, generated, maps, snapshots, docs, binaries
FK_LOC_SKIP='(^|/)(package-lock\.json|yarn\.lock|pnpm-lock\.yaml|Cargo\.lock|composer\.lock|poetry\.lock|Gemfile\.lock)$|\.min\.|\.map$|\.snap$|_generated|/generated/|\.d\.ts$|\.(md|mdx|markdown|rst|adoc)$|\.(svg|png|jpe?g|gif|webp|ico|pdf|woff2?|ttf|eot|mp4|mov|zip|gz|tgz|lock)$'

fk_warn() { printf '[hooks] %s\n' "$*" >&2; }

fk_code_lines() { # $1 = file name (picks the comment syntax); source on stdin -> "code comment"
  # The LOC rule counts code, not comments; blank lines count as neither. Line-level
  # heuristic: a line that opens with code and ends with a comment is code.
  case "$1" in
    *.py) _st="py" ;;
    *.sql|*.lua|*.hs) _st="sql" ;;
    *.sh|*.bash|*.zsh|*.rb|*.yml|*.yaml|*.toml|*.pl|*.r|*.R|*.ex|*.exs|*.nix|*Makefile|*Dockerfile|*.mk|*.conf|*.cfg|*.ini) _st="hash" ;;
    *.html|*.vue|*.svelte|*.astro|*.xml) _st="web" ;;
    *) _st="c" ;;
  esac
  awk -v st="$_st" -v sq="'''" '
    function open_block(s,  tok, rest) {
      if ((st == "c" || st == "web" || st == "sql") && substr(s, 1, 2) == "/*") { tok = "*/"; rest = substr(s, 3) }
      else if (st == "web" && substr(s, 1, 4) == "<!--") { tok = "-->"; rest = substr(s, 5) }
      else if (st == "py" && (substr(s, 1, 3) == "\"\"\"" || substr(s, 1, 3) == sq)) { tok = substr(s, 1, 3); rest = substr(s, 4) }
      else return 0
      if (index(rest, tok) == 0) endtok = tok
      return 1
    }
    {
      s = $0; sub(/^[ \t]+/, "", s); sub(/[ \t\r]+$/, "", s)
      if (endtok != "") { com++; if (index(s, endtok)) endtok = ""; next }
      if (s == "") next
      if (open_block(s)) { com++; next }
      if ((st == "c" || st == "web") && substr(s, 1, 2) == "//") { com++; next }
      if ((st == "c" || st == "web") && substr(s, 1, 1) == "*") { com++; next }
      if ((st == "hash" || st == "py") && substr(s, 1, 1) == "#") { com++; next }
      if (st == "sql" && substr(s, 1, 2) == "--") { com++; next }
      code++
    }
    END { printf "%d %d\n", code, com }'
}

fk_root() { # [$1 = dir]
  git -C "${1:-.}" rev-parse --show-toplevel 2>/dev/null || echo "${1:-.}"
}

fk_config_block() { # [$1 = dir]; yaml body of the '## (pre)ship config' fence in CLAUDE.md
  _f="$(fk_root "${1:-.}")/CLAUDE.md"
  [ -f "$_f" ] || return 0
  # shellcheck disable=SC2016  # backtick fences are literal
  tr -d '\r' < "$_f" | sed -nE '/^## (pre)?ship config$/,/^## /p' \
    | sed -nE '/^```ya?ml$/,/^```$/p' | sed '1d;$d'
}

fk_yaml_get() { # $1 = key; reads a config block on stdin, trailing ' # comment' stripped
  sed -n "s/^$1:[[:space:]]*//p" | sed 's/[[:space:]]#.*$//; s/^#.*$//; s/[[:space:]]*$//' | head -1
}

fk_config_get() { # $1 = key [$2 = dir]
  fk_config_block "${2:-.}" | fk_yaml_get "$1"
}

fk_gitleaks_cfg() { # [$1 = dir]; repo-local .gitleaks.toml wins over the central one
  if [ -f "${1:-.}/.gitleaks.toml" ]; then echo "${1:-.}/.gitleaks.toml"
  elif [ -f "$FK_CENTRAL_ROOT/hooks/.gitleaks.toml" ]; then echo "$FK_CENTRAL_ROOT/hooks/.gitleaks.toml"
  fi
}

fk_gitleaks() { # gitleaks <args> + the effective config and baseline of the repo in cwd
  _c="$(fk_gitleaks_cfg)"
  [ -n "$_c" ] && set -- "$@" --config "$_c"
  [ -f .gitleaks-baseline.json ] && set -- "$@" --baseline-path .gitleaks-baseline.json
  gitleaks "$@"
}

fk_default_branch() { # prints the default branch ref (origin/main, main...), or nothing
  git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null && return 0
  for _b in origin/main origin/master main master; do
    git rev-parse --verify --quiet "$_b" >/dev/null && { echo "$_b"; return 0; }
  done
  return 1
}
