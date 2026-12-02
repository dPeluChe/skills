# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# changelog: the deterministic half of a release. Lists changelog.d/ fragments with the PR
# that added each one (read from git, never from the fragment's text), the last release in
# CHANGELOG.md, the manifest version, and the next version. Read-only.
# Exit 0 clean, 1 findings (bad front matter, manifest version with no entry), 2 not run.

_cl_frag_meta() { # $1 = fragment -> "bump<US>important<US>first sentence"
  awk -v us=$'\037' '
    NR == 1 && /^---[ \t]*$/ { fm = 1; next }
    fm && /^---[ \t]*$/ { fm = 0; next }
    { sub(/\r$/, "") }
    fm && /^bump:/      { b = $0; sub(/^bump:[ \t]*/, "", b); sub(/[ \t]*(#.*)?$/, "", b) }
    fm && /^important:/ { i = $0; sub(/^important:[ \t]*/, "", i); sub(/[ \t]*(#.*)?$/, "", i) }
    fm { next }
    !done && NF {
      s = $0; sub(/^[-*][ \t]+/, "", s)
      if (match(s, /\.([ \t]|$)/)) s = substr(s, 1, RSTART)
      done = 1
    }
    END { printf "%s%s%s%s%s\n", (b ? b : "patch"), us, i, us, substr(s, 1, 100) }' "$1"
}

_cl_frag_pr() { # $1 = fragment path -> "#N", "uncommitted" or "?"
  local sub sha n
  git ls-files --error-unmatch -- "$1" >/dev/null 2>&1 || { echo uncommitted; return; }
  IFS=$'\037' read -r sha sub < <(git log --diff-filter=A --format='%H%x1f%s' -- "$1" | tail -1) || true
  [[ -z "$sha" ]] && { echo uncommitted; return; } # staged, never committed
  if [[ "$sub" =~ \(\#([0-9]+)\)[[:space:]]*$ ]]; then echo "#${BASH_REMATCH[1]}"; return; fi
  # merge-commit repos: the branch commit has no (#N); the merge that brought it in does
  sub="$(git log --ancestry-path --merges --reverse --format='%s' "$sha"..HEAD 2>/dev/null | head -1)"
  if [[ "$sub" =~ ^Merge\ pull\ request\ \#([0-9]+) ]]; then echo "#${BASH_REMATCH[1]}"; return; fi
  if [[ -n "$sha" ]] && command -v gh >/dev/null 2>&1; then
    n="$(gh pr list --state merged --search "$sha" --json number --jq '.[0].number' 2>/dev/null)"
    [[ -n "$n" && "$n" != null ]] && { echo "#$n"; return; }
  fi
  echo "?"
}

_cl_toml_version() { # $1 = table, $2 = file -> version under [table] only
  awk -v t="[$1]" '
    /^\[/ { s = $0; sub(/[ \t]*(#.*)?$/, "", s); in_t = (s == t); next }
    in_t && /^version[ \t]*=/ {
      v = $0; sub(/^version[ \t]*=[ \t]*/, "", v)
      if (match(v, /^["\047][^"\047]+["\047]/)) { print substr(v, 2, RLENGTH - 2); exit }
    }' "$2"
}

_cl_manifest() { # -> "file<US>version" of the first manifest that spells a version
  local v
  if [[ -f package.json ]] && v="$(sed -nE 's/^[^"]*("[^"]*"[^"]*)*"version"[[:space:]]*:[[:space:]]*"([^"]+)".*/\2/p' package.json | head -1)" && [[ -n "$v" ]]; then
    printf 'package.json\037%s\n' "$v"
  elif [[ -f Cargo.toml ]] && v="$(_cl_toml_version package Cargo.toml)" && [[ -n "$v" ]]; then
    printf 'Cargo.toml\037%s\n' "$v"
  elif [[ -f pyproject.toml ]] && v="$(_cl_toml_version project pyproject.toml)" && [[ -n "$v" ]]; then
    printf 'pyproject.toml\037%s\n' "$v"
  elif [[ -f VERSION ]] && v="$(tr -d '[:space:]' < VERSION)" && [[ -n "$v" ]]; then
    printf 'VERSION\037%s\n' "$v"
  fi
}

_cl_last_release() { # $1 = changelog -> "version<US>date" of the first released heading
  # accepts "## [1.2.0] - 2026-01-01", "## [1.2.0], date", "## v2026.11.29", "## 0.15.8, date (...)"
  awk -v us=$'\037' '
    /^## / {
      h = substr($0, 4)
      if (tolower(h) ~ /unreleased|sin publicar|no publicado|sin versi(o|ó|Ó)n/) next
      if (match(h, /v?[0-9]+\.[0-9]+(\.[0-9]+)*/)) {
        v = substr(h, RSTART, RLENGTH); sub(/^v/, "", v)
        d = ""; if (match(h, /[0-9]{4}-[0-9]{2}-[0-9]{2}/)) d = substr(h, RSTART, RLENGTH)
        print v us d; exit
      }
    }' "$1"
}

_cl_next() { # $1 = last version, $2 = highest bump -> next version
  local last="$1" bump="$2" today ma mi pa
  if [[ "$last" =~ ^20[0-9]{2}\.[0-9]{2}\.[0-9]{2} ]]; then # calver vYYYY.MM.DD[.N]
    today="$(date +%Y.%m.%d)"
    if [[ "$last" == "$today" ]]; then echo "$today.2"
    elif [[ "$last" == "$today".* ]]; then echo "$today.$(( ${last##*.} + 1 ))"
    else echo "$today"; fi
    return
  fi
  IFS=. read -r ma mi pa <<<"$last"
  [[ "$ma$mi${pa:-0}" =~ ^[0-9]+$ ]] || { echo "?"; return; }
  case "$bump" in
    major) echo "$((ma + 1)).0.0" ;;
    minor) echo "$ma.$((mi + 1)).0" ;;
    *)     echo "$ma.$mi.$(( ${pa:-0} + 1 ))" ;;
  esac
}

run_changelog() {
  local target="${1:-.}" root
  root="$(git -C "$target" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x changelog: not a git repo: $target" >&2; return 2; }
  cd "$root" || return 2
  echo "-- changelog ($root)"

  local log="" last="" ldate="" mf="" mv="" findings=0
  if [[ -f CHANGELOG.md ]]; then log=CHANGELOG.md
  elif [[ -f docs/CHANGELOG.md ]]; then log=docs/CHANGELOG.md
    echo "   note: docs/CHANGELOG.md; the default is the root (keep it if the repo declares docs/)"
  fi
  if [[ -n "$log" ]]; then
    IFS=$'\037' read -r last ldate < <(_cl_last_release "$log") || true
    echo "   changelog: $log (last release ${last:-none}${ldate:+ - $ldate})"
  else
    echo "   changelog: none"
  fi
  IFS=$'\037' read -r mf mv < <(_cl_manifest) || true
  [[ -n "$mf" ]] && echo "   manifest: $mf $mv"
  if [[ -n "$log" && -n "$mv" ]] && ! grep -qE "^## .*\[?v?${mv//./\\.}\]?([^0-9.]|$)" "$log"; then
    echo "  x $mf says $mv and $log has no heading for it"
    findings=1
  fi

  local -a frags=()
  local f
  for f in changelog.d/*.md; do
    [[ -f "$f" ]] || continue
    case "$(basename "$f")" in README.md|_*) continue ;; esac
    frags+=("$f")
  done
  if [[ ${#frags[@]} -eq 0 ]]; then
    echo "   fragments: none in changelog.d/"
    [[ "$findings" == 0 ]] && echo "ok changelog: nothing pending" || echo "x changelog: findings above"
    return "$findings"
  fi

  local top=patch b i s pr rows=""
  echo "   fragments: ${#frags[@]}"
  for f in "${frags[@]}"; do
    IFS=$'\037' read -r b i s < <(_cl_frag_meta "$f")
    case "$b" in patch|minor|major) ;; *) echo "  x $f: bump '$b' (patch, minor or major)"; findings=1; b="patch" ;; esac
    case "$i" in ""|security|regression|data-loss|blocker) ;; *) echo "  x $f: important '$i' (security, regression, data-loss or blocker)"; findings=1 ;; esac
    [[ "$b" == major || ( "$b" == minor && "$top" == patch ) ]] && top="$b"
    pr="$(_cl_frag_pr "$f")"
    rows+="$pr"$'\t'"$b"$'\t'"${i:--}"$'\t'"$f"$'\t'"$s"$'\n'
  done
  printf '%s' "$rows" | column -t -s$'\t' | sed 's/^/     /'
  [[ -n "$last" ]] && echo "   next version: $(_cl_next "$last" "$top") (highest bump: $top)"
  [[ "$last" =~ ^0\. && "$top" == major ]] && echo "   note: 0.x with a major fragment: going to 1.0.0 is the owner's call"
  if [[ "$findings" == 0 ]]; then echo "ok changelog: ${#frags[@]} fragment(s) ready to fold"
  else echo "x changelog: findings above"; fi
  return "$findings"
}
