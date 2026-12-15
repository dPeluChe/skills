# shellcheck shell=bash
# shellcheck disable=SC2154  # globals come from install.sh
# janitor: read-only audit of this repo's extra worktrees and local branches, each put in a
# bucket. It deletes nothing: it prints the commands for the `safe` rows, and the person runs
# them. Exit 0 (advisory), 2 when it could not run.
# Buckets: hold-wip (tracked edits), hold-open-pr, verify-recent (an agent session touched the
# worktree in the last JANITOR_RECENT_DAYS), unanalyzed (a signal could not be measured), review
# (untracked files, or none of the above), safe (merged into the base, or its PR merged into
# the base at this exact head). A false safe loses work, so every doubt lands before safe.

JANITOR_RECENT_DAYS="${JANITOR_RECENT_DAYS:-4}"
JANITOR_TRANSCRIPTS="${JANITOR_TRANSCRIPTS:-$HOME/.claude/projects}"

_jn_prs() { # -> "branch<TAB>#N/state<TAB>headSha<TAB>baseBranch"; non-zero when gh cannot tell
  command -v gh >/dev/null 2>&1 || return 1
  gh pr list --state all --limit 1000 --json number,state,headRefName,headRefOid,baseRefName \
    --jq '.[] | "\(.headRefName)\t#\(.number)/\(.state | ascii_downcase)\t\(.headRefOid)\t\(.baseRefName)"' 2>/dev/null
}

_JN_RECENT=()
_jn_recent_load() { # transcripts from the last N days, listed once per run
  local f
  _JN_RECENT=()
  [[ -d "$JANITOR_TRANSCRIPTS" ]] || return 0
  while IFS= read -r -d '' f; do _JN_RECENT+=("$f"); done \
    < <(find "$JANITOR_TRANSCRIPTS" -name '*.jsonl' -mtime "-$JANITOR_RECENT_DAYS" -print0 2>/dev/null)
}

_jn_recent() { # $1 = path; 0 when a recent transcript names it (as git lists it; a symlinked spelling is missed)
  [[ ${#_JN_RECENT[@]} -gt 0 ]] || return 1
  # rg: a day of transcripts can be GBs, where BSD grep takes ~50 s and rg under 1 s
  local rc
  if command -v rg >/dev/null 2>&1; then
    rg --no-config -qF -e "$1/" -e "$1\"" -- "${_JN_RECENT[@]}" 2>/dev/null; rc=$?
    (( rc <= 1 )) && return "$rc" # 0 found, 1 not found; anything else: rg broke, ask grep
  fi
  env LC_ALL=C grep -qF -e "$1/" -e "$1\"" -- "${_JN_RECENT[@]}" 2>/dev/null
}

_jn_sq() { # shell-quote one word for a printed command
  printf "'%s'" "${1//\'/\'\\\'\'}"
}

_jn_remote() { # $1 = upstream, $2 = track ("[ahead 1, behind 2]", "[gone]", "")
  if [[ -z "$1" ]]; then echo local
  elif [[ "$2" == *gone* ]]; then echo gone
  elif [[ -z "$2" ]]; then echo pushed
  else echo "$2" | tr -d '[],' | sed 's/ahead /+/; s/behind /-/; s/ //g'
  fi
}

_jn_dirty() { # $1 = worktree path -> clean | wip:N | scratch:N | ?
  local p n
  p="$(git -C "$1" status --porcelain 2>/dev/null)" || { echo "?"; return; }
  [[ -z "$p" ]] && { echo clean; return; }
  n="$(grep -cv '^??' <<<"$p" || true)"
  if [[ "$n" -gt 0 ]]; then echo "wip:$n"; else echo "scratch:$(grep -c '^??' <<<"$p" || true)"; fi
}

_jn_bucket() { # $1 merged, $2 dirty, $3 pr, $4 pr merged into the base at this head (yes|no), $5 worktree or ""
  if [[ "$2" == wip:* ]]; then echo hold-wip
  elif [[ "$3" == */open ]]; then echo hold-open-pr
  elif [[ -n "$5" ]] && _jn_recent "$5"; then echo verify-recent
  elif [[ "$2" == "?" ]]; then echo unanalyzed
  elif [[ "$2" == scratch:* ]]; then echo review
  elif [[ "$1" == yes || "$4" == yes ]]; then echo safe
  elif [[ "$3" == "?" ]]; then echo unanalyzed
  else echo review; fi
}

run_janitor() {
  local target="${1:-.}" root base main_wt prs="" prs_ok=0 now
  root="$(git -C "$target" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x janitor: not a git repo: $target" >&2; return 2; }
  cd "$root" || return 2
  base="${JANITOR_BASE:-$(fk_default_branch || true)}"
  git rev-parse --verify --quiet "$base^{commit}" >/dev/null 2>&1 \
    || { echo "x janitor: no base ref (pass --base <ref>)" >&2; return 2; }
  main_wt="$(git worktree list --porcelain | awk '/^worktree /{ sub(/^worktree /, ""); print; exit }')"
  if prs="$(_jn_prs)"; then prs_ok=1; fi
  now="$(date +%s)"

  echo "-- janitor ($root, base $base; read-only, deletes nothing)"
  df -h "$root" 2>/dev/null | awk 'NR == 2 { print "   disk: " $4 " free of " $2 }'
  [[ "$prs_ok" == 0 ]] && echo "   note: PR state not measured (gh missing or not authenticated); squash-merged branches land in unanalyzed"

  # One pass over refs and worktrees: per-branch git calls take a minute on a repo with 300 branches.
  local merged_set wt_map def_short main_br
  merged_set="$(git for-each-ref --merged "$base" --format='%(refname:short)' refs/heads)"
  wt_map="$(git worktree list --porcelain | awk '
    /^worktree / { if (p) print p "\037" b "\037" h; p = substr($0, 10); b = ""; h = "" }
    /^HEAD /     { h = substr($0, 6) }
    /^branch /   { b = substr($0, 8); sub(/^refs\/heads\//, "", b) }
    END { if (p) print p "\037" b "\037" h }')"
  def_short="${base#origin/}"
  main_br="$(git -C "$main_wt" symbolic-ref --quiet --short HEAD 2>/dev/null || true)"
  # run from inside an extra worktree: that one and its branch are where the person stands
  local here_br
  here_br="$(git symbolic-ref --quiet --short HEAD 2>/dev/null || true)"
  _jn_recent_load

  local -a rows=()
  local br sha ts up track wt merged dirty remote pr prhead prbase prsafe size bucket
  # US (\037) separators: read collapses empty TAB fields (no upstream, detached worktree)
  while IFS=$'\037' read -r br sha ts up track; do
    [[ "$br" == "$def_short" || "$br" == "$main_br" || "$br" == "$here_br" ]] && continue
    wt="$(awk -F'\037' -v b="$br" '$2 == b { print $1; exit }' <<<"$wt_map")"
    if grep -qxF "$br" <<<"$merged_set"; then merged=yes; else merged=no; fi
    remote="$(_jn_remote "$up" "$track")"
    pr="-" prhead="" prbase="" prsafe=no
    if [[ "$prs_ok" == 1 ]]; then
      IFS=$'\t' read -r pr prhead prbase < <(awk -F'\t' -v b="$br" '$1 == b { print $2 "\t" $3 "\t" $4; exit }' <<<"$prs") || true
      [[ -z "$pr" ]] && pr="-"
      if [[ "$pr" == */merged && "$prhead" == "$sha" ]]; then
        if [[ "$prbase" == "$def_short" ]]; then prsafe=yes; else pr="$pr->$prbase"; fi
      fi
    else pr="?"; fi
    if [[ -n "$wt" ]]; then dirty="$(_jn_dirty "$wt")"; size="$(du -sh "$wt" 2>/dev/null | awk '{print $1}')"
    else dirty="-"; size="-"; fi
    bucket="$(_jn_bucket "$merged" "$dirty" "$pr" "$prsafe" "$wt")"
    rows+=("$( [[ -n "$wt" ]] && echo worktree || echo branch )	$(( (now - ts) / 86400 ))d	$merged	$dirty	$remote	$pr	$size	$bucket	${wt:-$br}")
  done < <(git for-each-ref refs/heads \
    --format='%(refname:short)%1f%(objectname)%1f%(committerdate:unix)%1f%(upstream:short)%1f%(upstream:track)')

  # detached worktrees have no branch row
  local h
  while IFS=$'\037' read -r wt br h; do
    [[ -z "$wt" || -n "$br" || "$wt" == "$main_wt" || "$wt" == "$root" ]] && continue
    if git merge-base --is-ancestor "$h" "$base" 2>/dev/null; then merged=yes; else merged=no; fi
    dirty="$(_jn_dirty "$wt")"; size="$(du -sh "$wt" 2>/dev/null | awk '{print $1}')"
    ts="$(git log -1 --format=%ct "$h" 2>/dev/null || echo "$now")"
    bucket="$(_jn_bucket "$merged" "$dirty" - no "$wt")"
    rows+=("worktree	$(( (now - ts) / 86400 ))d	$merged	$dirty	detached	-	$size	$bucket	$wt")
  done <<<"$wt_map"

  if [[ ${#rows[@]} -eq 0 ]]; then
    echo "ok janitor: no extra worktrees or local branches"
    return 0
  fi
  { printf 'KIND\tAGE\tMERGED\tDIRTY\tREMOTE\tPR\tSIZE\tBUCKET\tWHAT\n'
    printf '%s\n' "${rows[@]}" | sort -t$'\t' -k8,8 -k9,9; } | fk_table '   '

  local -a cmds=()
  local line kind what
  for line in "${rows[@]}"; do
    IFS=$'\t' read -r kind _ merged _ _ pr _ bucket what <<<"$line"
    [[ "$bucket" == safe ]] || continue
    if [[ "$kind" == worktree ]]; then cmds+=("git worktree remove -- $(_jn_sq "$what")")
    elif [[ "$merged" == yes ]]; then cmds+=("git branch -d -- $(_jn_sq "$what")")
    else cmds+=("git branch -D -- $(_jn_sq "$what")   # squash-merged as $pr at this head: -d refuses")
    fi
  done
  echo "-- $(printf '%s\n' "${rows[@]}" | awk -F'\t' '{ c[$8]++ } END { for (k in c) printf "%s %d  ", k, c[k] }')"
  if [[ ${#cmds[@]} -gt 0 ]]; then
    echo "   safe rows, for the person to run after a look (re-check with \`git merge-base --is-ancestor\`):"
    printf '     %s\n' "${cmds[@]:0:25}"
    [[ ${#cmds[@]} -gt 25 ]] && echo "     ... and $(( ${#cmds[@]} - 25 )) more safe rows (the table lists them all)"
  fi
  return 0
}
