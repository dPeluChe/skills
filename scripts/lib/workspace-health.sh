# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# workspace-health: a workspace is a root repo that only indexes sub-repos cloned inside it.
# Findings (exit 1) are what lets work land in the wrong repo or keeps a clone from rebuilding:
# a sub-repo the root does not ignore, repos.txt out of step with the folders, a tracked path
# outside .workspace-allowed, a sub-repo with no remote. Notes name the missing piece of the
# contract and what to add. Read-only, no fetch. Exit 0 clean, 1 findings, 2 not a workspace.
# A root that declares the contract (.workspace-allowed or a lock-root job) with no clones yet is an
# empty workspace, checked like any other. Formats: docs/GUIDES/WORKSPACE.md

_WH_SUBS=(); _WH_OTHERS=()
_wh_scan() { # classify the direct children of $PWD into sub-repos and other folders
  local d
  _WH_SUBS=(); _WH_OTHERS=()
  for d in */; do
    d="${d%/}"
    [[ "$d" == "*" || -L "$d" ]] && continue
    if is_repo_root "$d"; then _WH_SUBS+=("$d"); else _WH_OTHERS+=("$d"); fi
  done
}


_wh_declared() { # $1 = parent dir, $2 = child folder; 0 when the parent indexes that child on purpose
  # a lock-root job alone is not enough: a plain folder of projects can lock its root too
  [[ -f "$1/.workspace-allowed" ]] && return 0
  awk -v c="$2" '$1 == c { f = 1 } END { exit !f }' "$1/repos.txt" 2>/dev/null && return 0
  grep -qE "\"path\"[[:space:]]*:[[:space:]]*\"(\./)?$2/?\"" "$1"/*.code-workspace 2>/dev/null
}

_wh_slug() { # remote url -> owner/name, lowercased (hosts treat owner and name case-insensitively)
  local u="${1%/}"; u="${u%.git}"
  case "$u" in
    *://*) u="${u#*://}"; u="${u#*/}" ;;
    *@*:*) u="${u#*:}" ;;
  esac
  printf '%s' "$u" | tr '[:upper:]' '[:lower:]'
}

_wh_repos() { # repos.txt -> "<folder> <owner/name>" per entry; a clone URL counts as its owner/name
  local folder repo
  while read -r folder repo _ || [[ -n "$folder" ]]; do
    [[ -z "$folder" || "$folder" == \#* ]] && continue
    repo="${repo%$'\r'}"; [[ "$repo" == \#* ]] && repo=""
    printf '%s %s\n' "$folder" "$([[ -n "$repo" ]] && _wh_slug "$repo")"
  done < repos.txt
}

_wh_root_rules() { # what the root tracks and whether git stops a commit there; 1 on findings
  local line out ex=() rc=0
  if [[ -f .workspace-allowed ]]; then
    # glob, not literal: an entry like docs/*/*.md admits what it names; a plain name still matches itself
    while IFS= read -r line || [[ -n "$line" ]]; do
      line="${line%$'\r'}"; line="${line%%#*}"; line="${line%"${line##*[![:space:]]}"}"
      [[ -n "$line" ]] && ex+=(":(exclude,glob)$line")
    done < .workspace-allowed
    out="$(git -c core.quotePath=false ls-files -- . ${ex[@]+"${ex[@]}"} | tr '\n' ' ')"
    if [[ -n "$out" ]]; then
      echo "  x tracked outside .workspace-allowed: ${out:0:300}"; rc=1
    fi
  else
    echo "   note: no .workspace-allowed: nothing fails when a file is forced in with 'git add -f'"
  fi
  case "$(lock_root_state "$PWD")" in
    none) echo "   note: no lock-root pre-commit job: a commit at the root is not stopped (lefthook job + WORKSPACE_INDEX=1 escape)" ;;
    inactive) echo "  x lock-root job in lefthook.yml, but git runs no pre-commit stub for it: a commit at the root is not stopped; run: flowkit hooks --lock-root"
      rc=1 ;;
  esac
  return "$rc"
}

_wh_empty() { # $1 = root with the contract and no clones yet
  local findings=0 folder slug n=0
  echo "-- workspace-health ($1, empty workspace: no sub-repos cloned yet)"
  git check-ignore -q "__wh_probe_$$" 2>/dev/null \
    || echo "   note: the root does not ignore by default ('*' in .gitignore): new folders here are trackable"
  if [[ -f repos.txt ]]; then
    while read -r folder slug; do
      n=$((n + 1)); echo "   note: repos.txt lists $folder${slug:+ ($slug)}, not cloned here (run the workspace setup)"
    done < <(_wh_repos)
  else
    echo "   note: no repos.txt (<folder> <owner/name> per line): a fresh clone has nothing to rebuild"
  fi
  _wh_root_rules || findings=1
  [[ -f CLAUDE.md || -f AGENTS.md || -f README.md ]] \
    || echo "   note: no CLAUDE.md, AGENTS.md or README.md at the root: agents land here with no map"
  if [[ "$findings" == 0 ]]; then echo "ok workspace-health: empty workspace, ready to index $n listed sub-repo(s)"
  else echo "x workspace-health: findings above"; fi
  return "$findings"
}

_wh_state() { # $1 = sub-repo -> "; "-joined branch, dirty, ahead/behind, docs and hooks notes
  local s="$1" line head="" up="" ab="" dirty=0 def out=()
  while IFS= read -r line; do
    case "$line" in
      "# branch.head "*) head="${line#\# branch.head }" ;;
      "# branch.upstream "*) up="${line#\# branch.upstream }" ;;
      "# branch.ab "*) ab="${line#\# branch.ab }" ;;
      "#"*) ;;
      *) dirty=$((dirty + 1)) ;;
    esac
  done < <(git -C "$s" status --porcelain=v2 --branch 2>/dev/null)
  def="$(cd "$s" && fk_default_branch || true)"; def="${def#origin/}"
  if [[ "$head" == "(detached)" ]]; then out+=("detached HEAD")
  elif [[ -n "$def" && -n "$head" && "$head" != "$def" ]]; then out+=("on $head (default $def)"); fi
  (( dirty > 0 )) && out+=("$dirty uncommitted")
  if [[ -n "$up" && -n "$ab" ]]; then
    local ahead="${ab%% *}" behind="${ab##* }"
    ahead="${ahead#+}"; behind="${behind#-}"
    (( ahead > 0 )) && out+=("$ahead unpushed")
    (( behind > 0 )) && out+=("$behind behind (as of last fetch)")
  fi
  [[ -f "$s/CLAUDE.md" || -f "$s/AGENTS.md" ]] || out+=("no CLAUDE.md/AGENTS.md")
  lefthook_any_cfg "$s" \
    || out+=("no lefthook config file (flowkit hooks, then --verify)")
  [[ ${#out[@]} -gt 0 ]] || return 0
  local j; j="$(printf '%s; ' "${out[@]}")"; printf '%s' "${j%; }"
}

run_workspace_health() {
  local target="${1:-.}" root parent
  root="$(git -C "$target" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x workspace-health: not a git repo: $target" >&2; return 2; }
  cd "$root" || return 2
  _wh_scan
  if [[ ${#_WH_SUBS[@]} -eq 0 ]]; then
    # climb only into a parent that declares the contract, not any repo that holds projects
    parent="$(cd .. && git rev-parse --show-toplevel 2>/dev/null || true)"
    if [[ -n "$parent" && "$parent" != "$root" ]] && _wh_declared "$parent" "$(basename "$root")"; then
      root="$parent"; cd "$root" || return 2; _wh_scan
    fi
  fi
  if [[ ${#_WH_SUBS[@]} -eq 0 ]]; then
    ws_root_declared . && { _wh_empty "$root"; return $?; }
    echo "-- workspace-health: $root has no sub-repos: not a workspace"; return 2
  fi
  local -a subs=("${_WH_SUBS[@]}") slugs=()
  echo "-- workspace-health ($root, ${#subs[@]} sub-repos)"
  local findings=0 s i url

  # 1. the root must not be able to take a sub-repo's files
  # status, not check-ignore: check-ignore answers per pattern and misreads a negated folder
  local ign loose=()
  ign="$(git status --porcelain --ignored -- "${subs[@]}" 2>/dev/null | sed -n 's/^!! //p')"
  for s in "${subs[@]}"; do grep -qxF "$s/" <<<"$ign" || loose+=("$s"); done
  if [[ ${#loose[@]} -gt 0 ]]; then
    echo "  x not ignored by the root: ${loose[*]} (a 'git add -A' here stages them; ignore all with '*' and allowlist the index)"
    findings=1
  fi
  git check-ignore -q "__wh_probe_$$" 2>/dev/null \
    || echo "   note: the root does not ignore by default ('*' in .gitignore): new folders here are trackable"

  # 2. repos.txt: the list a fresh clone rebuilds from
  for s in "${subs[@]}"; do
    url="$(git -C "$s" remote get-url origin 2>/dev/null || true)"
    [[ -z "$url" ]] && { echo "  x $s has no origin remote: nothing to clone it back from"; findings=1; }
    slugs+=("$(_wh_slug "$url")")
  done
  if [[ -f repos.txt ]]; then
    local folder repo listed=" " slug
    while read -r folder repo; do
      listed+="$folder "
      slug="-"
      for i in "${!subs[@]}"; do [[ "${subs[$i]}" == "$folder" ]] && slug="${slugs[$i]}"; done
      if [[ "$slug" == "-" ]]; then
        echo "   note: repos.txt lists $folder, not cloned here (run the workspace setup)"
      elif [[ -n "$repo" && "$slug" != "$repo" ]]; then
        echo "  x $folder: repos.txt says $repo, origin is ${slug:-none}"; findings=1
      fi
    done < <(_wh_repos)
    for s in "${subs[@]}"; do
      [[ "$listed" == *" $s "* ]] || { echo "  x $s is a sub-repo missing from repos.txt: a fresh clone will not have it"; findings=1; }
    done
  else
    echo "   note: no repos.txt (<folder> <owner/name> per line): a fresh clone cannot rebuild the workspace. From what is here:"
    for i in "${!subs[@]}"; do printf '         %s %s\n' "${subs[$i]}" "${slugs[$i]}"; done
  fi
  local dups
  dups="$(for i in "${!subs[@]}"; do printf '%s\t%s\n' "${subs[$i]}" "${slugs[$i]}"; done \
          | awk -F'\t' '$2 != "" { n[$2]++; f[$2] = f[$2] " " $1 } END { for (k in n) if (n[k] > 1) print k ":" f[k] }')"
  [[ -n "$dups" ]] && while IFS= read -r s; do echo "   note: same remote cloned twice: $s (intended, or a stale copy?)"; done <<<"$dups"

  # 3. what the root itself tracks (git's own pathspecs apply the allowlist), and the lock
  _wh_root_rules || findings=1

  # 4. the map agents read
  if [[ -f CLAUDE.md || -f AGENTS.md || -f README.md ]]; then
    local unnamed=()
    for s in "${subs[@]}"; do grep -qF -- "$s" CLAUDE.md AGENTS.md README.md 2>/dev/null || unnamed+=("$s"); done
    [[ ${#unnamed[@]} -gt 0 ]] && echo "   note: root docs never name: ${unnamed[*]}"
  else
    echo "   note: no CLAUDE.md, AGENTS.md or README.md at the root: agents land here with no map"
  fi
  local cw
  for cw in *.code-workspace; do
    [[ -f "$cw" ]] || continue
    local missing=()
    for s in "${subs[@]}"; do grep -qE "\"path\"[[:space:]]*:[[:space:]]*\"(\./)?$s/?\"" "$cw" || missing+=("$s"); done
    [[ ${#missing[@]} -gt 0 ]] && echo "   note: $cw has no folder for: ${missing[*]}"
  done

  # 5. folders at the root that are neither a sub-repo nor tracked
  local d tracked stray=()
  tracked="$(git -c core.quotePath=false ls-files)"
  for d in ${_WH_OTHERS[@]+"${_WH_OTHERS[@]}"}; do
    [[ "$d" == .* ]] && continue
    awk -v p="$d/" 'index($0, p) == 1 { f = 1; exit } END { exit !f }' <<<"$tracked" || stray+=("$d")
  done
  [[ ${#stray[@]} -gt 0 ]] && echo "   note: folders at the root that are not repos and not tracked: ${stray[*]} (work that belongs in a sub-repo?)"

  # 6. each sub-repo on its own
  local st
  for s in "${subs[@]}"; do
    st="$(_wh_state "$s")"
    [[ -n "$st" ]] && echo "   $s: $st"
  done

  if [[ "$findings" == 0 ]]; then echo "ok workspace-health: the root indexes ${#subs[@]} sub-repos and cannot take their files"
  else echo "x workspace-health: findings above"; fi
  return "$findings"
}
