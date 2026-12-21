# shellcheck shell=bash
# shellcheck disable=SC2154  # globals (REPIN_DIR, REPIN_APPLY, REMOTE_URL, ...) come from install.sh/util.sh
# ── repin-all: upgrade --repin --all, move the hooks pin in every wired repo under a folder ──
# Sourced by scripts/install.sh. Dry run by default, --apply executes. Guide: docs/GUIDES/HOOKS.md
# Run-wide constants set once by run_repin_all: RA_TAG, RA_PRBR, RA_GH. Per-repo state travels as arguments.

RA_US=$'\037'

ra_gh_slug() { # $1 = git url -> owner/repo when it is a github.com remote, else nothing
  printf '%s\n' "$1" | sed -nE 's#^([a-zA-Z+]+://)?([^@/]*@)?github\.com[:/]([^/]+/[^/]+)$#\3#p' \
    | sed -E 's#/+$##; s#\.git$##'
}

ra_first_error() { # $1 = command output -> the line that says what broke, trimmed
  local clean line
  clean="$(printf '%s\n' "$1" | sed $'s/\x1b\\[[0-9;]*m//g')"
  line="$(printf '%s\n' "$clean" | grep -m1 -iE 'not found|error|fatal:|failed|denied|rejected|declined' || true)"
  [[ -n "$line" ]] || line="$(printf '%s\n' "$clean" | grep -m1 -v '^[[:space:]]*$' || true)"
  line="$(printf '%s' "$line" | sed -E 's/^[[:space:]|>]+//; s/^(│|┃)[[:space:]]*//')"
  printf '%s\n' "${line:0:140}"
}

ra_git() { # $1 = root, rest = git args; on failure prints "FAILED: git <cmd>: <error>" and returns 1
  local root="$1" out
  shift
  out="$(git -C "$root" "$@" 2>&1)" && return 0
  echo "FAILED: git $1: $(ra_first_error "$out")"
  return 1
}

ra_switch() { # $1 = root, rest = switch args, the branch last
  # a failing post-checkout hook makes switch exit 1 after it has switched
  local root="$1" out
  shift
  out="$(ra_git "$root" switch -q "$@")" && return 0
  [[ "$(git -C "$root" symbolic-ref -q --short HEAD)" == "${*: -1}" ]] && return 0
  echo "$out"; return 1
}

ra_newer() { # $1 = hooks-v* tag; true when the remote lists it above $RA_TAG (newest first)
  local t
  while IFS= read -r t; do
    [[ "$t" == "$RA_TAG" ]] && return 1
    [[ "$t" == "$1" ]] && return 0
  done <<<"$HOOKS_TAGS"
  return 1
}

ra_walk() { # $1 = dir, $2 = levels left; prints repo roots (a .git DIR; worktrees are skipped)
  local d="$1" left="$2" c tracked=""
  [[ -f "$d/.git" ]] && return 0
  if [[ -d "$d/.git" ]] && is_repo_root "$d"; then
    printf '%s\n' "$d"
    # a work tree's tracked folders hold no repos; untracked ones may (a workspace's sub-repos)
    tracked="$(git -C "$d" ls-tree --name-only HEAD 2>/dev/null || true)"
  fi
  [[ "$left" -gt 0 ]] || return 0
  for c in "$d"/*/; do
    c="${c%/}"
    [[ -d "$c" && ! -L "$c" ]] || continue
    case "${c##*/}" in node_modules|_archive_|[Aa]rchived|ARCHIVED) continue ;; esac
    [[ -n "$tracked" ]] && grep -qxF -- "${c##*/}" <<<"$tracked" && continue
    ra_walk "$c" $((left - 1))
  done
}

ra_is_skills() { # $1 = repo root, $2 = this clone (pwd -P), $3 = remote_key; the skills repo is never planned
  [[ "$(cd "$1" && pwd -P)" == "$2" ]] \
    || [[ "$(url_norm "$(git -C "$1" config --get remote.origin.url 2>/dev/null || true)")" == "$3" ]]
}

ra_kind() { # $1 = repo, $2 = this clone, $3 = remote_key -> RA_KIND skills|wired|workspace|unwired
  RA_CFGS=""; RA_KIDS=0; RA_LOCKED=""; RA_CHILDREN=""
  if ra_is_skills "$1" "$2" "$3"; then RA_KIND=skills
  elif RA_CFGS="$(lefthook_cfg_files "$1")"; then RA_KIND=wired
  else
    RA_CHILDREN="$(list_child_repos "$1")"
    RA_KIDS="$(printf '%s' "$RA_CHILDREN" | grep -c . || true)"
    if [[ "$RA_KIDS" -gt 0 ]] || ws_root_empty "$1" ""; then
      RA_KIND=workspace; RA_LOCKED="$(lock_root_state "$1")"
    else RA_KIND=unwired; fi
  fi
  return 0
}

ra_last_commit() { # $1 = repo -> "<epoch> <yyyy-mm-dd>", "0 -" with no commit
  git -C "$1" log -1 --format='%ct %cs' 2>/dev/null || echo "0 -"
}

ra_pins() { # $1 = root, $2 = config files -> distinct pins joined by +
  local f cur pins=""
  for f in $2; do
    cur="$(cfg_pinned_ref "$1/$f")"
    case "+$pins+" in *"+$cur+"*) ;; *) pins="${pins:+$pins+}$cur" ;; esac
  done
  printf '%s\n' "$pins"
}

ra_push_action() { # $1 = github owner/repo or empty, $2 = branch, $3 = root -> the plan's push action
  local n prot=0
  if [[ -n "$1" && "$RA_GH" == 1 ]]; then
    # classic protection or a ruleset that demands a PR; a ruleset is not visible in /protection
    if gh api "repos/$1/branches/$2/protection" --silent >/dev/null 2>&1; then prot=1
    else
      n="$(gh api "repos/$1/rules/branches/$2" \
           --jq '[.[] | select(.type == "pull_request")] | length' 2>/dev/null || true)"
      [[ "${n:-0}" =~ ^[1-9] ]] && prot=1
    fi
  fi
  if [[ "$prot" == 1 ]]; then echo "PR (protected)"
  # unprotected is not consent: only the opt-in the default-branch nudge honors allows a direct push
  elif [[ "$(fk_config_get default_branch_ok "$3")" != "true" ]]; then echo "PR (repo policy)"
  elif [[ -z "$1" || "$RA_GH" != 1 ]]; then echo "push (may become PR)"
  else echo "commit+push"; fi
}

ra_pin_skip() { # $1 = pin, $2 = where it was read -> why it must not move, or nothing
  if [[ "$1" == "(default)" || -z "$1" ]]; then echo "no ref: line in $2"
  elif pin_off_tag_list "$1"; then echo "$1 in $2 is not in the tag list"
  elif [[ "$1" == hooks-v* ]] && ra_newer "$1"; then echo "$2 pinned newer ($1)"
  fi
}

ra_prbr_free() { # $1 = root, $2 = PR action -> it, or a skip: a second PR would collide with an earlier attempt's branch
  if git -C "$1" show-ref -q --verify "refs/heads/$RA_PRBR"; then echo "skip: branch $RA_PRBR exists (earlier attempt)"
  else echo "$2"; fi
}

ra_classify_work() { # $1 = root, $2 = config files, $3 = branch -> record; 1 = nothing here for a PR
  # the pin that matters is the default branch's: the checkout is not touched and may already have the tag
  local root="$1" up f cur why skips="" found="" tracked="" need="" loose="" act
  up="$(git -C "$root" symbolic-ref -q --short refs/remotes/origin/HEAD || true)"
  [[ "$up" != "origin/$3" ]] || return 1
  for f in $2; do
    if git -C "$root" ls-files --error-unmatch -- "$f" >/dev/null 2>&1; then
      tracked=1; cur="$([[ -z "$up" ]] || git -C "$root" show "$up:$f" 2>/dev/null | cfg_pinned_ref /dev/stdin)"
      [[ -n "$cur" ]] || continue
      found=1; [[ "$cur" == "$RA_TAG" ]] || need="${need:+$need }$f"
    else
      cur="$(cfg_pinned_ref "$root/$f")"; [[ "$cur" == "$RA_TAG" ]] || loose="${loose:+$loose }$f"
    fi
    [[ "$cur" == "$RA_TAG" ]] || { why="$(ra_pin_skip "$cur" "$f")"; skips="${skips}${why:+${skips:+; }$why}"; }
  done
  [[ -n "$tracked" ]] || return 1
  if [[ -z "$up" ]]; then act="skip: on $3 and origin's default branch is unknown (git remote set-head origin -a)"
  elif [[ -z "$found" ]]; then act="skip: on $3 and $up has no flowkit config (git fetch, or merge $3 first)"
  elif [[ -n "$skips" ]]; then act="skip: $skips"
  elif [[ -n "$need" ]]; then act="$(ra_prbr_free "$root" "PR from ${up#*/}")"
  elif [[ -n "$loose" ]]; then act="untracked, local only"
  elif [[ "$(ra_pins "$root" "$2")" != "$RA_TAG" ]]; then act="skip: $up is on $RA_TAG; update $3 from it"
  else act="already pinned"; fi
  printf '%s\n' "$loose$RA_US$need$RA_US$3$RA_US${up%%/*}$RA_US${up#*/}$RA_US$(ra_gh_slug \
    "$(git -C "$root" config --get remote.origin.url 2>/dev/null || true)")$RA_US$act"
}

ra_classify() { # $1 = root, $2 = config files -> one record: move track br remote upbr slug act
  local root="$1" f cur why move="" track="" skips="" gitdir br="" up="" remote="" upbr="" slug="" ahead act
  f="$(old_job_files "$root")"
  if [[ -z "$f" ]] && br="$(git -C "$root" symbolic-ref -q --short HEAD)" && [[ "$br" != main && "$br" != master ]]; then
    # with no origin there is nothing to open a PR against
    if git -C "$root" config --get remote.origin.url >/dev/null && ra_classify_work "$root" "$2" "$br"; then return 0; fi
    up="$(git -C "$root" symbolic-ref -q --short refs/remotes/origin/HEAD || true)"
  fi
  for f in $2; do
    cur="$(cfg_pinned_ref "$root/$f")"
    [[ "$cur" == "$RA_TAG" ]] && continue
    why="$(ra_pin_skip "$cur" "$f")"; skips="${skips}${why:+${skips:+; }$why}"
    move="${move:+$move }$f"
    git -C "$root" ls-files --error-unmatch -- "$f" >/dev/null 2>&1 && track="${track:+$track }$f"
  done
  [[ -z "$move" ]] || { f="$(old_job_files "$root")"; [[ -z "$f" ]] || skips="${skips:+$skips; }$f override job ship-config-gate (rename it preship-config-gate first)"; }
  ra_rec() { printf '%s\n' "$move$RA_US$track$RA_US$br$RA_US$remote$RA_US$upbr$RA_US$slug$RA_US$1"; }
  [[ -z "$skips" ]] || { ra_rec "skip: $skips"; return 0; }
  [[ -n "$move" ]] || { ra_rec "already pinned"; return 0; }
  [[ -n "$track" ]] || { ra_rec "untracked, local only"; return 0; }
  git -C "$root" rev-parse -q --verify HEAD >/dev/null || { ra_rec "skip: no commits"; return 0; }
  # shellcheck disable=SC2086  # $track is a list of plain config basenames
  git -C "$root" diff --quiet HEAD -- $track 2>/dev/null || { ra_rec "skip: dirty"; return 0; }
  gitdir="$root/.git"
  if [[ -e "$gitdir/MERGE_HEAD" || -e "$gitdir/CHERRY_PICK_HEAD" \
        || -d "$gitdir/rebase-merge" || -d "$gitdir/rebase-apply" ]]; then
    ra_rec "skip: merge or rebase in progress"; return 0
  fi
  br="$(git -C "$root" symbolic-ref -q --short HEAD)" || { ra_rec "skip: detached HEAD"; return 0; }
  [[ "$br" == main || "$br" == master || "${up#*/}" == "$br" ]] || { ra_rec "commit on $br"; return 0; }
  up="$(git -C "$root" rev-parse -q --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)" \
    || { ra_rec "commit only (no upstream)"; return 0; }
  remote="$(git -C "$root" config --get "branch.$br.remote" || echo "${up%%/*}")"
  upbr="${up#"$remote"/}"
  ahead="$(git -C "$root" rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)"
  # pushing now would publish those commits too
  [[ "$ahead" == 0 ]] || { ra_rec "skip: $br ahead of $up by $ahead"; return 0; }
  slug="$(ra_gh_slug "$(git -C "$root" config --get "remote.$remote.url" 2>/dev/null || true)")"
  act="$(ra_push_action "$slug" "$br" "$root")"
  [[ "$act" != "PR ("* ]] || act="$(ra_prbr_free "$root" "$act")"
  ra_rec "$act"
}

ra_restore() { # $1 = root, $2 = tracked files: back to HEAD (they had no other edits)
  # shellcheck disable=SC2086
  git -C "$1" checkout -q HEAD -- $2 2>/dev/null || true
}

ra_commit() { # $1 = root, $2 = tracked files; hooks on; a failure restores the files
  local out
  # shellcheck disable=SC2086
  if ! out="$(git -C "$1" commit -q -m "chore: pin hooks to $RA_TAG" -- $2 2>&1)"; then
    ra_restore "$1" "$2"
    echo "commit FAILED: $(ra_first_error "$out")"
    return 1
  fi
}

ra_open_pr() { # $1 = root, $2 = remote, $3 = base branch, $4 = github owner/repo; the commit is on $RA_PRBR
  local out url
  if ! out="$(git -C "$1" push -q -u "$2" "$RA_PRBR" 2>&1)"; then
    echo "PR FAILED: $(ra_first_error "$out") (commit kept on $RA_PRBR)"; return 1
  fi
  if [[ -z "$4" ]]; then echo "pushed $RA_PRBR; open the PR by hand (not a GitHub remote)"; return 0; fi
  if [[ "$RA_GH" != 1 ]]; then echo "pushed $RA_PRBR; open the PR by hand (gh not authenticated)"; return 0; fi
  if url="$(gh pr create -R "$4" --head "$RA_PRBR" --base "$3" --title "chore: pin hooks to $RA_TAG" \
       --body "Moves the central hooks pin to $RA_TAG (flowkit upgrade --repin --all)." 2>&1)"; then
    echo "PR $(printf '%s\n' "$url" | grep -m1 -oE 'https://[^ ]+' || echo "$url")"
  else
    echo "PR FAILED: $(ra_first_error "$url") (pushed $RA_PRBR)"; return 1
  fi
}

ra_ship_from_default() { # root track remote base slug: the pin PR from a temporary worktree of the default branch
  # the checkout, its branch and its uncommitted work stay as they are
  local root="$1" track="$2" remote="$3" base="$4" slug="$5" tmp wt f out="" rc=0 drop=1
  ra_git "$root" fetch -q "$remote" "$base" || return 1
  tmp="$(mktemp -d)"; wt="$tmp/pin"
  # as in ra_switch: a failing post-checkout exits 1 with the worktree already made
  if ! out="$(ra_git "$root" worktree add -q --no-track -b "$RA_PRBR" "$wt" FETCH_HEAD)" \
     && [[ "$(git -C "$wt" symbolic-ref -q --short HEAD 2>/dev/null)" != "$RA_PRBR" ]]; then
    rm -rf "$tmp"; git -C "$root" worktree prune
    git -C "$root" branch -q -D "$RA_PRBR" 2>/dev/null || true # made by us even when the checkout failed
    echo "$out"; return 1
  fi
  for f in $track; do
    [[ -f "$wt/$f" ]] && set_pinned_ref "$wt/$f" "$RA_TAG" && [[ "$(cfg_pinned_ref "$wt/$f")" == "$RA_TAG" ]] && continue
    out="FAILED: $f on $remote/$base has no ref: line to move"; rc=1; break
  done
  if [[ "$rc" == 0 ]]; then
    if git -C "$wt" diff --quiet; then out="already on $RA_TAG in $remote/$base (update this branch to get it)"
    elif out="$(ra_commit "$wt" "$track")"; then
      drop=0; out="$(ra_open_pr "$wt" "$remote" "$base" "$slug")" || rc=1
    else rc=1; fi
  fi
  # ours, just created: --force only skips what a hook may have left in it
  git -C "$root" worktree remove --force "$wt" >/dev/null 2>&1 || true
  rm -rf "$tmp"
  [[ "$drop" == 0 ]] || git -C "$root" branch -q -D "$RA_PRBR" 2>/dev/null || true
  echo "$out"; return "$rc"
}

ra_ship_pin() { # root move track br remote upbr slug act -> one outcome line (last), 1 on failure
  local root="$1" move="$2" track="$3" br="$4" remote="$5" upbr="$6" slug="$7" act="$8" f out rc=0
  if [[ "$act" == "PR from "* ]]; then
    ra_ship_from_default "$root" "$track" "$remote" "$upbr" "$slug" || rc=1
    # untracked, local only: after the network worked, or their new scripts would be missing
    [[ "$rc" != 0 ]] || for f in $move; do set_pinned_ref "$root/$f" "$RA_TAG" || true; done
    # the commit synced only the new pin's scripts; the checkout still runs the old ones
    if command -v lefthook >/dev/null 2>&1; then refresh_remotes_cache "$root" >/dev/null || true; fi
    return "$rc"
  fi
  for f in $move; do
    if ! set_pinned_ref "$root/$f" "$RA_TAG" || [[ "$(cfg_pinned_ref "$root/$f")" != "$RA_TAG" ]]; then
      echo "FAILED: the ref: line in $f did not move"; return 1
    fi
  done
  if command -v lefthook >/dev/null 2>&1; then refresh_remotes_cache "$root" >/dev/null || true; fi
  case "$act" in
    untracked*) echo "repinned, untracked (no commit)" ;;
    "commit on "*) ra_commit "$root" "$track" || return 1; echo "committed on $br (not pushed)" ;;
    "commit only"*) ra_commit "$root" "$track" || return 1; echo "committed on $br (no upstream, not pushed)" ;;
    "PR ("*)
      ra_switch "$root" -c "$RA_PRBR" || { ra_restore "$root" "$track"; return 1; }
      if ! ra_commit "$root" "$track"; then
        ra_switch "$root" "$br" && ra_git "$root" branch -q -D "$RA_PRBR"
        return 1
      fi
      ra_open_pr "$root" "$remote" "$br" "$slug" || rc=1
      ra_switch "$root" "$br" || return 1
      return "$rc" ;;
    *)
      ra_commit "$root" "$track" || return 1
      if out="$(git -C "$root" push -q "$remote" "HEAD:$upbr" 2>&1)"; then echo "pushed to $br"; return 0; fi
      # main goes back to where it was; the commit waits on its own branch
      ra_git "$root" branch -q "$RA_PRBR" || return 1
      ra_git "$root" reset -q --keep HEAD~1 || return 1
      if ! printf '%s\n' "$out" | grep -qE '\[remote rejected\]|\[rejected\]|protected branch|GH006'; then
        # our own pre-push hook failed: pushing the branch would run it again
        echo "PR FAILED: $(ra_first_error "$out") (commit kept on $RA_PRBR)"; return 1
      fi
      ra_open_pr "$root" "$remote" "$br" "$slug" ;;
  esac
}

ra_bucket() { # a plan action or an apply outcome -> its summary bucket
  case "$1" in
    skip:*) echo "skipped" ;;
    "commit on "*) echo "commit on a branch" ;;
    untracked*) echo "untracked (local only)" ;;
    "pushed to"*) echo "pushed" ;;
    *FAILED*) echo "failed" ;;
    "PR http"*) echo "PR opened" ;;
    "already on "*) echo "already pinned" ;;
    "pushed "*) echo "pushed (PR by hand)" ;;
    committed*) echo "committed (not pushed)" ;;
    repinned*) echo "repinned (local only)" ;;
    *) echo "$1" ;;
  esac
}

ra_count() { # newline list on stdin -> "n label, n label"
  grep -v '^$' | sort | uniq -c | awk '{ n = $1; $1 = ""; sub(/^ /, ""); printf "%s%d %s", (NR > 1 ? ", " : ""), n, $0 }'
}

RA_STATES="to move|skipped|up to date|inactive|not wired"

ra_addrow() { # $1 = path under the root, state pin date action -> appended to the caller's $rows
  local g="." n="$1" o
  case "$1" in */*) g="${1%%/*}"; n="${1#*/}" ;; esac
  case "$2" in "to move") o=1 ;; skipped) o=2 ;; "up to date") o=3 ;; inactive) o=4 ;; *) o=5 ;; esac
  printf -v n '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$g" "$o" "$n" "$2" "$3" "$4" "$5"
  rows="$rows$n"
}

# the icon in front of each state, so the eye finds what needs work
RA_ICONS="✓ up to date|✓ lock-root|→ to move|→ pending|✗ not wired|✗ no lock-root|✗ lock-root inactive|○ inactive|‼ skipped"

ra_icon() { # $1 = state -> RA_I = "<icon> <state>" (the state alone when it has no icon)
  local e rest="$RA_ICONS|"
  RA_I="$1"
  while [[ -n "$rest" ]]; do
    e="${rest%%|*}"; rest="${rest#*|}"
    [[ "${e#* }" == "$1" ]] && { RA_I="$e"; return 0; }
  done
}

ra_icons() { # TSV on stdin: column $1 of each row after the header gets its icon
  awk -F'\t' -v OFS='\t' -v c="$1" -v icons="$RA_ICONS" '
    BEGIN { n = split(icons, e, "|"); for (i = 1; i <= n; i++) { k = e[i]; sub(/^[^ ]+ /, "", k); m[k] = e[i] } }
    NR > 1 && ($c in m) { $c = m[$c] } { print }'
}

ra_table() { # TSV with a header on stdin -> aligned columns, or a markdown table with --md
  if [[ "$REPIN_MD" == 1 ]]; then
    awk -F'\t' '{ l = "|"; for (i = 1; i <= NF; i++) l = l " " $i " |"; print l
      if (NR == 1) { l = "|"; for (i = 1; i <= NF; i++) l = l " --- |"; print l } }'
  else fk_table "  "; fi
}

ra_render() { # $1 = rows, $2 = workspaces (rel kids lock-root date): one block per top folder
  local g sel counts verdict kind lock date root rst ract idx=""
  while IFS= read -r g; do
    sel="$(printf '%s' "$1" | awk -F'\t' -v g="$g" '$1 == g')"
    counts="$(printf '%s\n' "$sel" | awk -F'\t' -v states="$RA_STATES" '{ c[$4]++; t++ } END {
      n = split(states, o, "|")
      for (i = 1; i <= n; i++) if (c[o[i]]) s = s (s ? ", " : "") c[o[i]] " " o[i]
      v = (c["not wired"] == t) ? "not wired" : (c["to move"] + c["skipped"] == 0 && !c["not wired"]) ? "up to date" : "pending"
      print v "\t" s }')"
    verdict="${counts%%$'\t'*}"; counts="${counts#*$'\t'}"
    lock="$(printf '%s' "$2" | awk -F'\t' -v g="$g" '$1 == g { print $3 "\t" $4; exit }')"
    date="${lock#*$'\t'}"; lock="${lock%%$'\t'*}"
    if [[ -n "$lock" ]]; then kind="workspace, lock-root $lock"
    elif [[ "$g" == "." ]]; then kind="repos right in this folder"
    else kind="folder"; fi
    idx="${idx}${g}"$'\t'"${kind}"$'\t'"${verdict}"$'\t'"${counts}"$'\n'
    echo ""
    if [[ "$REPIN_MD" == 1 ]]; then
      ra_icon "$verdict"; printf '## %s\n\n%s · %s (%s)\n\n' "$g" "$kind" "$RA_I" "$counts"
    else
      echo "== $g  [$kind] $verdict ($counts)"
    fi
    # the workspace root itself: it only needs the lock-root job
    root="(root) $g"; [[ "$g" != . ]] || root="(root)"
    rst="lock-root"; ract="-"
    if [[ "$lock" == inactive ]]; then rst="lock-root inactive"; ract="flowkit hooks --lock-root"
    elif [[ "$lock" != active ]]; then rst="no lock-root"; ract="add the lock-root job: flowkit workspace-health"; fi
    { printf 'repo\tstate\thooks ref\tlast commit\taction\n'
      [[ -z "$lock" ]] || printf '%s\t%s\t-\t%s\t%s\n' "$root" "$rst" "${date:--}" "$ract"
      printf '%s\n' "$sel" | env LC_ALL=C sort -t$'\t' -k2,2n -k3,3 | cut -f3-; } | ra_icons 2 | ra_table
  done < <(printf '%s' "$1" | cut -f1 | env LC_ALL=C sort -u)
  echo ""
  if [[ "$REPIN_MD" == 1 ]]; then printf '## By folder\n\n'; else echo "-- by folder:"; fi
  { printf 'folder\tkind\tstate\trepos\n'; printf '%s' "$idx"; } | ra_icons 3 | ra_table
}

run_repin_all() {
  local root rel d self key cfgs now cutoff ct date line out n=0 rc=0
  local plan="" ni=0 workspaces="" skipped="" kinds="" fails="" prs="" rows="" nw=0 nw_recent=0
  local move track br remote upbr slug act i tmpd
  root="$(cd "${REPIN_DIR:-.}" 2>/dev/null && pwd -P)" || die "not a directory: ${REPIN_DIR:-.}"
  load_hooks_tags
  RA_TAG="${REPIN_TAG:-$HOOKS_LATEST}"
  [[ -n "$RA_TAG" ]] || die "no hooks-v* tag published yet -- nothing to pin to"
  hooks_tag_exists "$RA_TAG" || die "$RA_TAG is not a published hooks-v* tag (latest: ${HOOKS_LATEST:-none})"
  RA_PRBR="chore/pin-$RA_TAG"
  RA_GH=0
  command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1 && RA_GH=1
  self="$(cd "$REPO_DIR" && pwd -P)"; key="$(remote_key)"
  now="$(date +%s)"; cutoff=0
  [[ -z "$REPIN_ACTIVE" ]] || cutoff=$((now - REPIN_ACTIVE * 86400))
  tmpd="$(mktemp -d)"
  # reads only while planning: no optional index refresh behind a dry run
  export GIT_OPTIONAL_LOCKS=0

  while IFS= read -r d; do
    rel="${d#"$root"/}"; [[ "$d" == "$root" ]] && rel="."
    ra_kind "$d" "$self" "$key"
    case "$RA_KIND" in
      skills) skipped="${skipped}${rel}"$'\n'; continue ;;
      workspace) line="$(ra_last_commit "$d")"
                 workspaces="${workspaces}${rel}"$'\t'"$RA_KIDS"$'\t'"$RA_LOCKED"$'\t'"${line#* }"$'\n'; continue ;;
    esac
    line="$(ra_last_commit "$d")"; ct="${line%% *}"; date="${line#* }"
    if [[ "$RA_KIND" == unwired ]]; then
      nw=$((nw + 1))
      [[ "$ct" -lt "$cutoff" ]] && continue
      nw_recent=$((nw_recent + 1)); ra_addrow "$rel" "not wired" "-" "$date" "-"
      continue
    fi
    cfgs="$RA_CFGS"
    if [[ "$ct" -lt "$cutoff" ]]; then
      ni=$((ni + 1)); ra_addrow "$rel" inactive "$(ra_pins "$d" "$cfgs")" "$date" "left on its pin"
      continue
    fi
    # gh api round trips dominate: classify 8 repos at a time, each into its own file
    ( printf '%s\n' "${rel}${RA_US}${d}${RA_US}$(ra_pins "$d" "$cfgs")${RA_US}${date}${RA_US}$(ra_classify "$d" "$cfgs")" \
        > "$tmpd/$n" ) &
    n=$((n + 1))
    [[ $((n % 8)) != 0 ]] || wait
  done < <(ra_walk "$root" 3 | env LC_ALL=C sort)
  wait
  for ((i = 0; i < n; i++)); do plan="${plan}$(cat "$tmpd/$i")"$'\n'; done
  rm -rf "$tmpd"

  while IFS="$RA_US" read -r rel d line date move track br remote upbr slug act; do
    [[ -n "$rel" ]] || continue
    case "$act" in
      "already pinned") ra_addrow "$rel" "up to date" "$line" "$date" "-" ;;
      skip:*) ra_addrow "$rel" skipped "$line" "$date" "$act" ;;
      *) ra_addrow "$rel" "to move" "$line" "$date" "$act" ;;
    esac
  done <<<"${plan%$'\n'}"
  echo "-- repin plan: $n wired repo(s) under $root -> $RA_TAG$([[ "$REPIN_APPLY" == 1 ]] || echo " (dry run, nothing changes; --apply executes)")"
  echo "-- one block per top folder; a workspace (a root that holds sub-repos) shows its own row first: it only needs the lock-root job."
  echo "   hooks ref: the ref: in the repo's lefthook config (main = follows the skills main branch, not a release; a+b = two config files that disagree). Not the repo's branch."
  echo "   not wired: the agent in that repo or its workspace runs flowkit prompt hooks$([[ -z "$REPIN_ACTIVE" ]] || echo "; only repos with a commit in the last $REPIN_ACTIVE days are listed ($((nw - nw_recent)) older not-wired repo(s) hidden), inactive ones keep their pin")"
  [[ -z "$rows" ]] || ra_render "$rows" "$workspaces"
  [[ -z "$skipped" ]] || { echo ""; printf '%s' "$skipped" | sed 's/^/-- skipped: /; s/$/ (the skills repo itself)/'; }
  local tail_counts=""
  [[ "$ni" == 0 ]] || tail_counts="; $ni inactive (left alone)"
  [[ "$nw" == 0 ]] || tail_counts="$tail_counts; $nw not wired"
  [[ -z "$workspaces" ]] || tail_counts="$tail_counts; $(printf '%s' "$workspaces" | grep -c .) workspace(s)"

  echo ""
  if [[ "$REPIN_APPLY" != 1 ]]; then
    while IFS="$RA_US" read -r rel d line date move track br remote upbr slug act; do
      [[ -n "$rel" ]] && kinds="${kinds}$(ra_bucket "$act")"$'\n'
    done <<<"${plan%$'\n'}"
    echo "-- summary: $(printf '%s' "$kinds" | ra_count)$tail_counts"
    echo "-- dry run: nothing changed. Re-run with --apply to execute."
    exit 0
  fi

  unset GIT_OPTIONAL_LOCKS
  echo "-- applying"
  while IFS="$RA_US" read -r rel d line date move track br remote upbr slug act <&3; do
    [[ -n "$rel" ]] || continue
    case "$act" in "already pinned"|skip:*) kinds="${kinds}$(ra_bucket "$act")"$'\n'; continue ;; esac
    if out="$(ra_ship_pin "$d" "$move" "$track" "$br" "$remote" "$upbr" "$slug" "$act" 2>&1 </dev/null)"; then
      out="${out##*$'\n'}"
    else
      out="${out##*$'\n'}"; [[ "$out" == *FAILED* ]] || out="FAILED: $out"
      fails="${fails}  $rel: $out"$'\n'; rc=1
    fi
    echo "  $rel: $out"
    kinds="${kinds}$(ra_bucket "$out")"$'\n'
    case "$out" in "PR http"*) prs="${prs}  $rel: ${out#PR }"$'\n' ;; esac
  done 3<<<"${plan%$'\n'}"
  echo ""
  echo "-- summary: $(printf '%s' "$kinds" | ra_count)$tail_counts"
  [[ -z "$prs" ]] || { echo "-- PRs opened:"; printf '%s' "$prs"; }
  [[ -z "$fails" ]] || { echo "-- failures (main left as it was unless the line says otherwise; fix the repo, then re-run):"; printf '%s' "$fails"; }
  exit "$rc"
}
