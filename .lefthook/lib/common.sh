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

# quotePath off: git quotes a non-ASCII path, and a quoted path matches no pattern
fk_staged() { git -c core.quotePath=false diff --cached --name-only --diff-filter=ACMR; }

fk_push_range() { # $1 = local sha, $2 = remote sha, as git gives them to pre-push -> log range
  # a remote tip never fetched makes an invalid range, which gitleaks passes with exit 0
  case "$2" in
    *[!0]*) git cat-file -e "$2^{commit}" 2>/dev/null && { echo "$2..$1"; return 0; } ;;
  esac
  echo "$1 --not --remotes"
}

fk_docs_only() { # $1 = pushed file; docs, or hooks config that lint and the build never read
  case "$1" in *.md|lefthook.yml|lefthook-local.yml|.gitleaks-baseline.json) return 0 ;; esac
  return 1
}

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
  # shellcheck disable=SC2016  # awk code, not shell
  env LC_ALL=C awk -v st="$_st" -v sq="'''" '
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
      if ((st == "hash" || st == "py") && substr(s, 1, 1) == "#") { com++; next }
      if (st == "sql" && substr(s, 1, 2) == "--") { com++; next }
      code++
    }
    END { printf "%d %d\n", code, com }'
}

fk_clean_git_env() { # call in a subshell before user commands that run their own git
  # a hook inherits GIT_DIR and friends: a test's temp repo would act on the real one
  for _v in $(git rev-parse --local-env-vars 2>/dev/null); do unset "$_v"; done
}

fk_root() { # [$1 = dir]
  git -C "${1:-.}" rev-parse --show-toplevel 2>/dev/null || echo "${1:-.}"
}

fk_config_filter() { # CLAUDE.md on stdin -> yaml body of its '## (pre)ship config' fence
  # LC_ALL=C: one Latin-1 byte in CLAUDE.md stops tr, and the repo would look unconfigured
  # env sets it, not the shell: with no LANG, Homebrew's bash can crash on it in a child (exit 139)
  # shellcheck disable=SC2016  # awk code, not shell
  env LC_ALL=C tr -d '\r' | env LC_ALL=C awk '
    /^## / { on = ($0 ~ /^## (pre)?ship config$/); fence = 0; next }
    on && !fence && /^```ya?ml$/ { fence = 1; next }
    fence && /^```$/ { fence = 0; next }
    on && fence'
}

fk_config_block() { # [$1 = dir]; the config block of that repo's CLAUDE.md
  _f="$(fk_root "${1:-.}")/CLAUDE.md"
  [ -f "$_f" ] || return 0
  fk_config_filter < "$_f"
}

fk_yaml_get() { # $1 = key; reads a config block on stdin
  # a ' #' inside quotes is not a comment; quotes around the whole value are YAML's, not the shell's
  # shellcheck disable=SC2016  # awk code, not shell
  env LC_ALL=C awk -v k="$1:" -v sq="'" '!got && index($0, k) == 1 {
    got = 1; $0 = substr($0, length(k) + 1); sub(/^[[:space:]]+/, "")
    q = ""; out = ""
    for (i = 1; i <= length($0); i++) {
      c = substr($0, i, 1)
      if (c == "\\" && q != sq) { out = out c substr($0, i + 1, 1); i++; continue }
      if (q == "") {
        if (c == "\"" || c == sq) q = c
        else if (c == "#" && (i == 1 || substr($0, i - 1, 1) ~ /[[:space:]]/)) break
      } else if (c == q) q = ""
      out = out c
    }
    sub(/[[:space:]]+$/, "", out)
    f = substr(out, 1, 1); n = length(out)
    if (n > 1 && (f == "\"" || f == sq) && substr(out, n) == f && index(substr(out, 2, n - 2), f) == 0)
      out = substr(out, 2, n - 2)
    print out
  }'
}

fk_config_get() { # $1 = key [$2 = dir]
  fk_config_block "${2:-.}" | fk_yaml_get "$1"
}

fk_install_cmd() { # $1 = repo dir; the node install for its lockfile, nothing without package.json
  # the one lockfile table: the deps hint and the CI setup (scripts/lib/ci.sh) both read it
  if [ -f "$1/pnpm-lock.yaml" ]; then echo "pnpm install --frozen-lockfile"
  elif [ -f "$1/yarn.lock" ] && [ -f "$1/.yarnrc.yml" ]; then echo "yarn install --immutable"
  elif [ -f "$1/yarn.lock" ]; then echo "yarn install --frozen-lockfile"
  elif [ -f "$1/bun.lock" ] || [ -f "$1/bun.lockb" ]; then echo "bun install"
  elif [ -f "$1/package-lock.json" ]; then echo "npm ci"
  elif [ -f "$1/package.json" ]; then echo "npm install"
  fi
}

fk_deps_hint() { # $1 = repo root, $2 = exit code, $3 = command output file, $4 = next step
  # A tool missing because node deps were never installed reads like a code failure.
  if [ "$2" != 127 ]; then
    grep -qiE 'command not found|to get access to the typescript compiler' "$3" 2>/dev/null || return 1
  fi
  [ -f "$1/package.json" ] && [ ! -d "$1/node_modules" ] && [ ! -f "$1/.pnp.cjs" ] || return 1
  fk_warn "dependencies not installed (package.json, no node_modules): run \`$(fk_install_cmd "$1")\`, then $4"
  _main="$(fk_main_checkout_deps "$1")" \
    && fk_warn "  or, in this worktree, reuse the main checkout's (same lockfile): ln -s \"$_main/node_modules\" node_modules"
  return 0
}

fk_main_checkout_deps() { # $1 = repo root; prints the main checkout when $1 is a linked worktree
  # whose main checkout has node_modules installed from the same lockfile
  _d="$(git -C "$1" rev-parse --path-format=absolute --absolute-git-dir --git-common-dir 2>/dev/null)" || return 1
  _gd="$(printf '%s\n' "$_d" | sed -n 1p)"; _cd="$(printf '%s\n' "$_d" | sed -n 2p)"
  [ -n "$_cd" ] && [ "$_gd" != "$_cd" ] || return 1
  _m="${_cd%/.git}"
  [ -d "$_m/node_modules" ] || return 1
  for _l in package-lock.json pnpm-lock.yaml yarn.lock bun.lock bun.lockb; do
    [ -f "$1/$_l" ] || continue
    cmp -s "$1/$_l" "$_m/$_l" && { printf '%s\n' "$_m"; return 0; }
    return 1
  done
  return 1
}

fk_gitleaks_central() {
  [ -f "$FK_CENTRAL_ROOT/hooks/.gitleaks.toml" ] && echo "$FK_CENTRAL_ROOT/hooks/.gitleaks.toml"
  return 0
}

fk_gitleaks_pass() { # $1 = config (empty = gitleaks defaults), rest = gitleaks args
  _p="$1"; shift
  # logo, ANSI codes and the INF lines of a clean scan are noise in agent and CI logs;
  # a finding still prints ("leaks found" is a warning)
  set -- "$@" --no-banner --no-color --log-level warn
  if [ -n "$_p" ]; then gitleaks "$@" --config "$_p"
  # no --config would make gitleaks pick up ./.gitleaks.toml: pin its defaults instead
  else GITLEAKS_CONFIG_TOML="$(printf '[extend]\nuseDefault = true\n')" gitleaks "$@"
  fi
}

fk_gitleaks() { # gitleaks <args> for the repo in cwd: the central pass, then the repo-local one
  # A local config never runs alone: its [allowlist] mutes every rule it extends,
  # central ones included. FK_GITLEAKS_BASELINE/IGNORE: gate.sh --base pins the PR base's.
  _fk_bl="${FK_GITLEAKS_BASELINE:-.gitleaks-baseline.json}"
  [ -f "$_fk_bl" ] && set -- "$@" --baseline-path "$_fk_bl"
  [ -n "${FK_GITLEAKS_IGNORE:-}" ] && set -- "$@" --gitleaks-ignore-path "$FK_GITLEAKS_IGNORE"
  _fk_rc=0
  fk_gitleaks_pass "$(fk_gitleaks_central)" "$@" || _fk_rc=$?
  if [ -f .gitleaks.toml ]; then
    fk_gitleaks_pass .gitleaks.toml "$@" || { _fk_r=$?; [ "$_fk_rc" = 0 ] && _fk_rc=$_fk_r; }
  fi
  return "$_fk_rc"
}

fk_default_branch() { # prints the default branch ref (origin/main, main...), or nothing
  git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null && return 0
  for _b in origin/main origin/master main master; do
    git rev-parse --verify --quiet "$_b" >/dev/null && { echo "$_b"; return 0; }
  done
  return 1
}
