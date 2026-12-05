# shellcheck shell=bash
# shellcheck disable=SC2154  # globals (REPIN_DIR, REPIN_APPLY, REMOTE_URL, ...) come from install.sh/util.sh
# ── repin-all: upgrade --repin --all, move the hooks pin in every wired repo under a folder ──
# Sourced by scripts/install.sh. Dry run by default, --apply executes. Guide: docs/GUIDES/HOOKS.md

refresh_remotes_cache() { # $1 = repo root; one status line, return 1 when lefthook install failed
  local root="$1" name gitdir
  name="$(basename "$root")"
  gitdir="$(git -C "$root" rev-parse --absolute-git-dir)"
  # same trap as repo-wire: lefthook 2.x ignores a GIT_CONFIG_* scope override
  # and installs into the GLOBAL hooksPath, clobbering the chain wrappers. Pin
  # a LOCAL hooksPath first, but never over a hooksPath the project set itself.
  if local_tracked_hookspath "$root" >/dev/null; then
    # versioned hooks dir: install --force would rewrite tracked files
    echo "-- $name: tracked core.hooksPath -- remotes not refreshed here; run: flowkit hooks"
  elif { [[ -n "$(git -C "$root" config --local --get core.hooksPath 2>/dev/null)" ]] \
         || [[ -z "$(git config --global --get core.hooksPath 2>/dev/null)" ]] \
         || git -C "$root" config core.hooksPath "$gitdir/hooks"; } \
       && ( cd "$root" && lefthook install --force >/dev/null 2>&1 ); then
    echo "ok $name: remotes refreshed (lefthook install re-synced this repo's cache)"
  else
    echo "x $name: lefthook install failed -- remotes NOT refreshed"
    return 1
  fi
}

ra_slug() { # $1 = git url -> host/owner/repo, lowercase; local paths come back as paths
  printf '%s\n' "$1" | sed -E 's#^[a-zA-Z+]+://##; s#^[^@/]*@##; s#^([^/:]+):#\1/#; s#/+$##; s#\.git$##' \
    | tr '[:upper:]' '[:lower:]'
}

ra_first_error() { # $1 = command output -> the line that says what broke, trimmed
  local clean line
  clean="$(printf '%s\n' "$1" | sed $'s/\x1b\\[[0-9;]*m//g')"
  line="$(printf '%s\n' "$clean" | grep -m1 -iE 'command not found|error|fatal:|failed|denied|rejected|declined' || true)"
  [[ -n "$line" ]] || line="$(printf '%s\n' "$clean" | grep -m1 -v '^[[:space:]]*$' || true)"
  line="$(printf '%s' "$line" | sed -E 's/^[[:space:]|>]+//; s/^(│|┃)[[:space:]]*//')"
  printf '%s\n' "${line:0:140}"
}

ra_newer() { # $1 = hooks-v* tag; true when the remote lists it above $RA_TAG (newest first)
  local t
  while IFS= read -r t; do
    [[ "$t" == "$RA_TAG" ]] && return 1
    [[ "$t" == "$1" ]] && return 0
  done <<<"$HOOKS_TAGS"
  return 1
}

ra_push_action() { # $1 = root; RA_REMOTE/RA_BR set; sets RA_ACT and RA_GHSLUG
  local url slug n
  url="$(git -C "$1" config --get "remote.$RA_REMOTE.url" 2>/dev/null || true)"
  slug="$(ra_slug "$url")"
  case "$slug" in github.com/*/*) RA_GHSLUG="${slug#github.com/}" ;; esac
  if [[ -z "$RA_GHSLUG" || "$RA_GH" != 1 ]]; then RA_ACT="push (may become PR)"; return 0; fi
  # classic protection or a ruleset that demands a PR; a ruleset is not visible in /protection
  if gh api "repos/$RA_GHSLUG/branches/$RA_BR/protection" --silent >/dev/null 2>&1; then
    RA_ACT="PR (protected)"; return 0
  fi
  n="$(gh api "repos/$RA_GHSLUG/rules/branches/$RA_BR" \
       --jq '[.[] | select(.type == "pull_request")] | length' 2>/dev/null || true)"
  if [[ "${n:-0}" =~ ^[1-9] ]]; then RA_ACT="PR (protected)"; else RA_ACT="commit+push"; fi
}

ra_classify() { # $1 = root; sets RA_PIN RA_MOVE RA_TRACK RA_BR RA_REMOTE RA_UPBR RA_ACT; 1 = not wired
  local root="$1" cfgs f cur pins="" move="" tracked="" gitdir up ahead
  RA_PIN=""; RA_MOVE=""; RA_TRACK=""; RA_BR=""; RA_REMOTE=""; RA_UPBR=""; RA_ACT=""; RA_GHSLUG=""
  cfgs="$(lefthook_cfg_files "$root")" || return 1
  for f in $cfgs; do
    cur="$(cfg_pinned_ref "$root/$f")"
    case " $pins " in *" $cur "*) ;; *) pins="${pins:+$pins }$cur" ;; esac
    [[ "$cur" == "$RA_TAG" ]] && continue
    if [[ "$cur" == "(default)" || -z "$cur" ]]; then
      RA_ACT="skip: no ref: line in $f"
    elif [[ "$cur" == hooks-v* ]] && ! hooks_tag_exists "$cur"; then
      RA_ACT="skip: $cur not in the tag list"
    elif [[ "$cur" == hooks-v* ]] && ra_newer "$cur"; then
      RA_ACT="skip: pinned newer ($cur)"
    fi
    move="${move:+$move }$f"
    git -C "$root" ls-files --error-unmatch -- "$f" >/dev/null 2>&1 && tracked="${tracked:+$tracked }$f"
  done
  RA_PIN="${pins// /+}"
  [[ -z "$RA_ACT" ]] || return 0
  [[ -n "$move" ]] || { RA_ACT="already pinned"; return 0; }
  RA_MOVE="$move"; RA_TRACK="$tracked"
  [[ -n "$tracked" ]] || { RA_ACT="untracked, local only"; return 0; }
  git -C "$root" rev-parse -q --verify HEAD >/dev/null || { RA_ACT="skip: no commits"; return 0; }
  # shellcheck disable=SC2086  # $tracked is a list of plain config basenames
  git -C "$root" diff --quiet HEAD -- $tracked 2>/dev/null || { RA_ACT="skip: dirty"; return 0; }
  gitdir="$(git -C "$root" rev-parse --absolute-git-dir)"
  if [[ -e "$gitdir/MERGE_HEAD" || -e "$gitdir/CHERRY_PICK_HEAD" \
        || -d "$gitdir/rebase-merge" || -d "$gitdir/rebase-apply" ]]; then
    RA_ACT="skip: merge or rebase in progress"; return 0
  fi
  RA_BR="$(git -C "$root" symbolic-ref -q --short HEAD)" || { RA_ACT="skip: detached HEAD"; return 0; }
  case "$RA_BR" in main|master) ;; *) RA_ACT="commit on $RA_BR"; return 0 ;; esac
  up="$(git -C "$root" rev-parse -q --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)" \
    || { RA_ACT="commit only (no upstream)"; return 0; }
  RA_REMOTE="$(git -C "$root" config --get "branch.$RA_BR.remote" || echo "${up%%/*}")"
  RA_UPBR="${up#"$RA_REMOTE"/}"
  ahead="$(git -C "$root" rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)"
  # pushing now would publish those commits too
  [[ "$ahead" == 0 ]] || { RA_ACT="skip: $RA_BR ahead of $up by $ahead"; return 0; }
  git -C "$root" show-ref -q --verify "refs/heads/$RA_PRBR" \
    && { RA_ACT="skip: branch $RA_PRBR exists"; return 0; }
  ra_push_action "$root"
}

ra_commit() { # $1 = root; commits RA_TRACK with hooks on; a failure restores the files
  local out
  # shellcheck disable=SC2086
  if ! out="$(git -C "$1" commit -q -m "chore: pin hooks to $RA_TAG" -- $RA_TRACK 2>&1)"; then
    # shellcheck disable=SC2086
    git -C "$1" checkout -q HEAD -- $RA_TRACK 2>/dev/null || true
    echo "commit FAILED: $(ra_first_error "$out")"
    return 1
  fi
}

ra_open_pr() { # $1 = root; the pin commit is on $RA_PRBR; pushes it and opens the PR
  local root="$1" out url
  if ! out="$(git -C "$root" push -q -u "$RA_REMOTE" "$RA_PRBR" 2>&1)"; then
    echo "PR FAILED: $(ra_first_error "$out") (commit kept on $RA_PRBR)"; return 1
  fi
  if [[ -z "$RA_GHSLUG" ]]; then echo "pushed $RA_PRBR; open the PR by hand (not a GitHub remote)"; return 0; fi
  if [[ "$RA_GH" != 1 ]]; then echo "pushed $RA_PRBR; open the PR by hand (gh not authenticated)"; return 0; fi
  if url="$(gh pr create -R "$RA_GHSLUG" --head "$RA_PRBR" --base "$RA_BR" \
       --title "chore: pin hooks to $RA_TAG" \
       --body "Moves the central hooks pin to $RA_TAG (flowkit upgrade --repin --all)." 2>&1)"; then
    echo "PR $(printf '%s\n' "$url" | grep -m1 -oE 'https://[^ ]+' || echo "$url")"
  else
    echo "PR FAILED: $(ra_first_error "$url") (pushed $RA_PRBR)"; return 1
  fi
}

ra_apply() { # $1 = root, RA_* from ra_classify -> prints one outcome
  local root="$1" f out rc=0
  for f in $RA_MOVE; do
    if ! set_pinned_ref "$root/$f" "$RA_TAG" || [[ "$(cfg_pinned_ref "$root/$f")" != "$RA_TAG" ]]; then
      echo "FAILED: the ref: line in $f did not move"; return 1
    fi
  done
  if command -v lefthook >/dev/null 2>&1; then refresh_remotes_cache "$root" >/dev/null || true; fi
  case "$RA_ACT" in
    untracked*) echo "repinned, untracked (no commit)" ;;
    "commit on "*) ra_commit "$root" && echo "committed on $RA_BR (not pushed)" ;;
    "commit only"*) ra_commit "$root" && echo "committed on $RA_BR (no upstream, not pushed)" ;;
    "PR (protected)")
      git -C "$root" switch -q -c "$RA_PRBR" || { echo "FAILED: could not create $RA_PRBR"; return 1; }
      if ra_commit "$root"; then
        ra_open_pr "$root" || rc=1
        git -C "$root" switch -q "$RA_BR"
      else
        git -C "$root" switch -q "$RA_BR"; git -C "$root" branch -q -D "$RA_PRBR"; rc=1
      fi
      return "$rc" ;;
    *)
      ra_commit "$root" || return 1
      if out="$(git -C "$root" push -q "$RA_REMOTE" "HEAD:$RA_UPBR" 2>&1)"; then
        echo "pushed to $RA_BR"
      else
        # main stays as it was: the commit moves to its own branch and goes up as a PR
        git -C "$root" branch -q "$RA_PRBR" && git -C "$root" reset -q --keep HEAD~1
        ra_open_pr "$root"
      fi ;;
  esac
}

ra_outcome_kind() { # outcome line -> summary bucket
  case "$1" in
    "pushed to"*) echo "pushed" ;;
    "PR FAILED"*|*FAILED*) echo "failed" ;;
    "PR "*) echo "PR opened" ;;
    "pushed "*) echo "pushed, PR by hand" ;;
    committed*) echo "committed (not pushed)" ;;
    repinned*) echo "repinned (local only)" ;;
    *) echo "$1" ;;
  esac
}

ra_count() { # newline list on stdin -> "n label, n label"
  grep -v '^$' | sort | uniq -c | awk '{ n = $1; $1 = ""; sub(/^ /, ""); printf "%s%d %s", (NR > 1 ? ", " : ""), n, $0 }'
}

run_repin_all() {
  local root rel d self now cutoff ct date i n=0 out line rc=0 fails="" prs="" kinds=""
  local -a P=() REL=() PIN=() DATE=() ACT=() MOVE=() TRACK=() BR=() REMOTE=() UPBR=() SLUG=()
  local inactive="" notwired="" skipped=""
  root="$(cd "${REPIN_DIR:-.}" 2>/dev/null && pwd -P)" || die "not a directory: ${REPIN_DIR:-.}"
  if [[ -n "$REPIN_ACTIVE" && ! "$REPIN_ACTIVE" =~ ^[0-9]+$ ]]; then die "--active needs a number of days"; fi
  load_hooks_tags
  RA_TAG="${REPIN_TAG:-$HOOKS_LATEST}"
  [[ -n "$RA_TAG" ]] || die "no hooks-v* tag published yet -- nothing to pin to"
  hooks_tag_exists "$RA_TAG" || die "$RA_TAG is not a published hooks-v* tag (latest: ${HOOKS_LATEST:-none})"
  RA_PRBR="chore/pin-hooks-$RA_TAG"
  RA_GH=0
  command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1 && RA_GH=1
  self="$(cd "$REPO_DIR" && pwd -P)"
  now="$(date +%s)"; cutoff=0
  [[ -z "$REPIN_ACTIVE" ]] || cutoff=$((now - REPIN_ACTIVE * 86400))
  # reads only while planning: no optional index refresh behind a dry run
  export GIT_OPTIONAL_LOCKS=0

  while IFS= read -r d; do
    d="$(dirname "$d")"
    rel="${d#"$root"/}"; [[ "$d" == "$root" ]] && rel="."
    if [[ "$(cd "$d" && pwd -P)" == "$self" ]] \
       || [[ "$(ra_slug "$(git -C "$d" config --get remote.origin.url 2>/dev/null || true)")" == "$(ra_slug "$REMOTE_URL")" ]]; then
      skipped="${skipped}${rel}"$'\n'; continue
    fi
    if ! ra_classify "$d"; then
      if [[ -f "$d/lefthook.yml" || -f "$d/lefthook-local.yml" ]]; then
        notwired="${notwired}${rel}"$'\t'"lefthook config without our remote"$'\n'
      else
        notwired="${notwired}${rel}"$'\t'"no lefthook config"$'\n'
      fi
      continue
    fi
    line="$(git -C "$d" log -1 --format='%ct %cs' 2>/dev/null || true)"
    ct="${line%% *}"; date="${line#* }"
    [[ -n "$line" ]] || { ct=0; date="-"; }
    if [[ "$ct" -lt "$cutoff" ]]; then
      inactive="${inactive}${rel}"$'\t'"$RA_PIN"$'\t'"$date"$'\n'; continue
    fi
    P[n]="$d"; REL[n]="$rel"; PIN[n]="$RA_PIN"; DATE[n]="$date"; ACT[n]="$RA_ACT"
    MOVE[n]="$RA_MOVE"; TRACK[n]="$RA_TRACK"; BR[n]="$RA_BR"; REMOTE[n]="$RA_REMOTE"
    UPBR[n]="$RA_UPBR"; SLUG[n]="$RA_GHSLUG"
    n=$((n + 1))
  done < <(find "$root" -maxdepth 4 \( -name node_modules -o -name _archive_ -o -iname archived \) -prune \
             -o -name .git -prune -print 2>/dev/null | LC_ALL=C sort)

  echo "-- repin plan: $n wired repo(s) under $root -> $RA_TAG$([[ "$REPIN_APPLY" == 1 ]] || echo " (dry run, nothing changes; --apply executes)")"
  if [[ "$n" -gt 0 ]]; then
    { printf 'repo\twired\tpin\tlast commit\taction\n'
      for ((i = 0; i < n; i++)); do
        printf '%s\tyes\t%s\t%s\t%s\n' "${REL[i]}" "${PIN[i]}" "${DATE[i]}" "${ACT[i]}"
      done; } | fk_table "  "
  fi
  if [[ -n "$inactive" ]]; then
    echo ""
    echo "-- inactive (no commit in the last $REPIN_ACTIVE days), left on their pin:"
    { printf 'repo\tpin\tlast commit\n'; printf '%s' "$inactive"; } | fk_table "  "
  fi
  if [[ -n "$notwired" ]]; then
    echo ""
    echo "-- not wired (never touched; to wire one, run flowkit hooks inside it):"
    printf '%s' "$notwired" | fk_table "  "
  fi
  [[ -z "$skipped" ]] || { echo ""; printf '%s' "$skipped" | sed 's/^/-- skipped: /; s/$/ (the skills repo itself)/'; }

  echo ""
  if [[ "$REPIN_APPLY" != 1 ]]; then
    for ((i = 0; i < n; i++)); do
      case "${ACT[i]}" in "commit on "*) kinds="${kinds}commit on a branch"$'\n' ;; skip:*) kinds="${kinds}skip"$'\n' ;;
        untracked*) kinds="${kinds}untracked (local only)"$'\n' ;;
        *) kinds="${kinds}${ACT[i]}"$'\n' ;; esac
    done
    echo "-- summary: $(printf '%s' "$kinds" | ra_count)${inactive:+; $(printf '%s' "$inactive" | grep -c .) inactive}${notwired:+; $(printf '%s' "$notwired" | grep -c .) not wired}"
    echo "-- dry run: nothing changed. Re-run with --apply to execute."
    exit 0
  fi

  unset GIT_OPTIONAL_LOCKS
  echo "-- applying"
  for ((i = 0; i < n; i++)); do
    case "${ACT[i]}" in
      "already pinned") kinds="${kinds}already pinned"$'\n'; continue ;;
      skip:*) kinds="${kinds}skipped"$'\n'; continue ;;
    esac
    RA_ACT="${ACT[i]}"; RA_MOVE="${MOVE[i]}"; RA_TRACK="${TRACK[i]}"; RA_BR="${BR[i]}"
    RA_REMOTE="${REMOTE[i]}"; RA_UPBR="${UPBR[i]}"; RA_GHSLUG="${SLUG[i]}"
    out="$(ra_apply "${P[i]}" 2>&1 | tail -1 || true)"
    echo "  ${REL[i]}: $out"
    kinds="${kinds}$(ra_outcome_kind "$out")"$'\n'
    case "$out" in
      *FAILED*) fails="${fails}  ${REL[i]}: $out"$'\n'; rc=1 ;;
      "PR "*) prs="${prs}  ${REL[i]}: ${out#PR }"$'\n' ;;
    esac
  done
  echo ""
  echo "-- summary: $(printf '%s' "$kinds" | ra_count)${inactive:+; $(printf '%s' "$inactive" | grep -c .) inactive (left alone)}${notwired:+; $(printf '%s' "$notwired" | grep -c .) not wired}"
  [[ -z "$prs" ]] || { echo "-- PRs opened:"; printf '%s' "$prs"; }
  [[ -z "$fails" ]] || { echo "-- failures (the original branch is untouched; fix the repo, then re-run):"; printf '%s' "$fails"; }
  exit "$rc"
}
