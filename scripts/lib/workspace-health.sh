# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# workspace-health: a workspace is a root repo that only indexes sub-repos cloned inside it.
# Findings (exit 1) are what lets work land in the wrong repo or keeps a clone from rebuilding:
# a sub-repo the root does not ignore, repos.txt out of step with the folders, a tracked path
# outside .workspace-allowed, a sub-repo with no remote. Notes name the missing piece of the
# contract and what to add. Read-only, no fetch. Exit 0 clean, 1 findings, 2 not a workspace.

_wh_subrepos() { # direct children that are git repos (dir or worktree .git file)
  local d
  for d in */; do
    d="${d%/}"
    [[ -L "$d" ]] && continue
    [[ -e "$d/.git" ]] && printf '%s\n' "$d"
  done
}

_wh_slug() { # remote url -> owner/name
  local u="${1%.git}"
  u="${u#*github.com[:/]}"; u="${u#*gitlab.com[:/]}"; u="${u#*bitbucket.org[:/]}"
  printf '%s' "$u"
}

_wh_allowed() { # $1 = path, $2 = allowlist text -> 0 when an exact line or a dir/ prefix covers it
  local line
  while IFS= read -r line; do
    line="${line%%#*}"; line="${line%"${line##*[![:space:]]}"}"
    [[ -z "$line" ]] && continue
    [[ "$1" == "$line" ]] && return 0
    [[ "$line" == */ && "$1" == "$line"* ]] && return 0
  done <<<"$2"
  return 1
}

run_workspace_health() {
  local target="${1:-.}" root parent
  root="$(git -C "$target" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x workspace-health: not a git repo: $target" >&2; return 2; }
  cd "$root" || return 2
  if [[ -z "$(_wh_subrepos)" ]]; then
    parent="$(cd .. && git rev-parse --show-toplevel 2>/dev/null || true)"
    if [[ -n "$parent" && "$parent" != "$root" ]] && (cd "$parent" && [[ -n "$(_wh_subrepos)" ]]); then
      root="$parent"; cd "$root" || return 2
    else
      echo "-- workspace-health: $root has no sub-repos: not a workspace"; return 2
    fi
  fi

  local -a subs=()
  local s
  while IFS= read -r s; do subs+=("$s"); done < <(_wh_subrepos)
  echo "-- workspace-health ($root, ${#subs[@]} sub-repos)"
  local findings=0 url slug

  # 1. the root must not be able to take a sub-repo's files
  local loose=()
  # status, not check-ignore: check-ignore answers per pattern and misreads a negated folder
  for s in "${subs[@]}"; do git status --porcelain --ignored -- "$s" 2>/dev/null | grep -q '^!! ' || loose+=("$s"); done
  if [[ ${#loose[@]} -gt 0 ]]; then
    echo "  x not ignored by the root: ${loose[*]} (a 'git add -A' here stages them; ignore all with '*' and allowlist the index)"
    findings=1
  fi
  grep -qE '^\*[[:space:]]*$' .gitignore 2>/dev/null \
    || echo "   note: .gitignore does not start from '*': new folders at the root are trackable by default"

  # 2. repos.txt: the list a fresh clone rebuilds from
  local -a remotes=()
  for s in "${subs[@]}"; do
    url="$(git -C "$s" remote get-url origin 2>/dev/null || true)"
    if [[ -z "$url" ]]; then echo "  x $s has no origin remote: nothing to clone it back from"; findings=1; fi
    remotes+=("$s $(_wh_slug "$url")")
  done
  if [[ -f repos.txt ]]; then
    local folder repo listed=" "
    while read -r folder repo _; do
      [[ -z "$folder" || "$folder" == \#* ]] && continue
      listed+="$folder "
      if [[ ! -e "$folder/.git" ]]; then
        echo "   note: repos.txt lists $folder, not cloned here (run the workspace setup)"
      else
        slug="$(_wh_slug "$(git -C "$folder" remote get-url origin 2>/dev/null || true)")"
        [[ -n "$repo" && "$slug" != "$repo" ]] \
          && { echo "  x $folder: repos.txt says $repo, origin is ${slug:-none}"; findings=1; }
      fi
    done < repos.txt
    for s in "${subs[@]}"; do
      [[ "$listed" == *" $s "* ]] || { echo "  x $s is a sub-repo missing from repos.txt: a fresh clone will not have it"; findings=1; }
    done
  else
    echo "   note: no repos.txt (<folder> <owner/name> per line): a fresh clone cannot rebuild the workspace. From what is here:"
    printf '         %s\n' "${remotes[@]}"
  fi
  local dups
  dups="$(printf '%s\n' "${remotes[@]}" | awk '$2 != "" { n[$2]++; f[$2] = f[$2] " " $1 } END { for (k in n) if (n[k] > 1) print k ":" f[k] }')"
  [[ -n "$dups" ]] && while IFS= read -r s; do echo "   note: same remote cloned twice: $s (intended, or a stale copy?)"; done <<<"$dups"

  # 3. what the root itself tracks
  local tracked; tracked="$(git -c core.quotePath=false ls-files)"
  if [[ -f .workspace-allowed ]]; then
    local allow f out=()
    allow="$(cat .workspace-allowed)"
    while IFS= read -r f; do
      [[ -z "$f" ]] && continue
      _wh_allowed "$f" "$allow" || out+=("$f")
    done <<<"$tracked"
    if [[ ${#out[@]} -gt 0 ]]; then
      echo "  x tracked outside .workspace-allowed: ${out[*]:0:8}$([[ ${#out[@]} -gt 8 ]] && echo " (+$((${#out[@]} - 8)))")"
      findings=1
    fi
  else
    echo "   note: no .workspace-allowed: nothing fails when a file is forced in with 'git add -f'"
  fi
  if ! grep -qE 'lock-root|WORKSPACE_INDEX' lefthook.yml 2>/dev/null; then
    echo "   note: no lock-root pre-commit job: a commit at the root is not stopped (lefthook job + WORKSPACE_INDEX=1 escape)"
  fi

  # 4. the map agents read
  local map=""
  for f in CLAUDE.md AGENTS.md README.md; do [[ -f "$f" ]] && { map="$f"; break; }; done
  if [[ -z "$map" ]]; then
    echo "   note: no CLAUDE.md, AGENTS.md or README.md at the root: agents land here with no map"
  else
    local unnamed=()
    for s in "${subs[@]}"; do grep -qF -- "$s" CLAUDE.md AGENTS.md README.md 2>/dev/null || unnamed+=("$s"); done
    [[ ${#unnamed[@]} -gt 0 ]] && echo "   note: root docs never name: ${unnamed[*]}"
  fi
  local cw
  for cw in *.code-workspace; do
    [[ -f "$cw" ]] || continue
    local missing=()
    for s in "${subs[@]}"; do grep -qE "\"path\"[[:space:]]*:[[:space:]]*\"(\./)?$s/?\"" "$cw" || missing+=("$s"); done
    [[ ${#missing[@]} -gt 0 ]] && echo "   note: $cw has no folder for: ${missing[*]}"
  done

  # 5. folders at the root that are neither a sub-repo nor tracked
  local d stray=()
  for d in */; do
    d="${d%/}"
    [[ -e "$d/.git" || "$d" == .* ]] && continue
    grep -q "^$d/" <<<"$tracked" || stray+=("$d")
  done
  [[ ${#stray[@]} -gt 0 ]] && echo "   note: folders at the root that are not repos and not tracked: ${stray[*]} (work that belongs in a sub-repo?)"

  # 6. each sub-repo on its own
  local br def dirty behind ahead
  local -a st
  for s in "${subs[@]}"; do
    st=()
    br="$(git -C "$s" branch --show-current 2>/dev/null)"
    def="$(git -C "$s" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || true)"; def="${def#origin/}"
    [[ -n "$def" && -n "$br" && "$br" != "$def" ]] && st+=("on $br (default $def)")
    [[ -z "$br" ]] && st+=("detached HEAD")
    dirty="$(git -C "$s" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
    (( dirty > 0 )) && st+=("$dirty uncommitted")
    if git -C "$s" rev-parse -q --verify '@{u}' >/dev/null 2>&1; then
      read -r behind ahead < <(git -C "$s" rev-list --left-right --count '@{u}...HEAD' 2>/dev/null || echo "0 0")
      (( ahead > 0 )) && st+=("$ahead unpushed")
      (( behind > 0 )) && st+=("$behind behind (as of last fetch)")
    fi
    [[ -f "$s/CLAUDE.md" || -f "$s/AGENTS.md" ]] || st+=("no CLAUDE.md/AGENTS.md")
    [[ -f "$s/lefthook.yml" || -f "$s/.lefthook.yml" || -f "$s/lefthook-local.yml" ]] || st+=("no lefthook config (flowkit hooks)")
    if [[ ${#st[@]} -gt 0 ]]; then local j; j="$(IFS=';'; echo "${st[*]}")"; echo "   $s: ${j//;/; }"; fi
  done

  if [[ "$findings" == 0 ]]; then echo "ok workspace-health: the root indexes ${#subs[@]} sub-repos and cannot take their files"
  else echo "x workspace-health: findings above"; fi
  return "$findings"
}
