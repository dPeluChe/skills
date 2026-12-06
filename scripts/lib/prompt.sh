# shellcheck shell=bash
# shellcheck disable=SC2154  # globals (PROMPT_DIR, PROMPT_ACTIVE, REPO_DIR) come from install.sh
# prompt hooks: the repos under a folder that flowkit hooks never wired, as a brief an agent follows.
# Re-running it is the check: a wired repo drops off the list. Read-only. Guide: docs/GUIDES/HOOKS.md

run_prompt_hooks() {
  local root d rel line ct date self key cutoff=0 note kids
  local repos="" roots="" n=0 nws=0 old=0
  root="$(cd "${PROMPT_DIR:-.}" 2>/dev/null && pwd -P)" || die "not a directory: ${PROMPT_DIR:-.}"
  self="$(cd "$REPO_DIR" && pwd -P)"; key="$(remote_key)"
  [[ -z "$PROMPT_ACTIVE" ]] || cutoff=$(( $(date +%s) - PROMPT_ACTIVE * 86400 ))
  export GIT_OPTIONAL_LOCKS=0

  while IFS= read -r d; do
    rel="${d#"$root"/}"; [[ "$d" == "$root" ]] && rel="."
    ra_is_skills "$d" "$self" "$key" && continue
    lefthook_cfg_files "$d" >/dev/null && continue
    kids="$(list_child_repos "$d")"
    if [[ -n "$kids" ]]; then
      _wh_lock_root "$d" || { roots="${roots}  ${rel}"$'\n'; nws=$((nws + 1)); }
      continue
    fi
    line="$(ra_last_commit "$d")"; ct="${line%% *}"; date="${line#* }"
    if [[ "$ct" -lt "$cutoff" ]]; then old=$((old + 1)); continue; fi
    note="-"
    [[ -f "$d/lefthook.yml" || -f "$d/lefthook-local.yml" ]] && note="has its own lefthook config"
    repos="${repos}${rel}"$'\t'"${date}"$'\t'"${note}"$'\n'; n=$((n + 1))
  done < <(ra_walk "$root" 3 | LC_ALL=C sort)

  local left_out=""
  [[ -z "$PROMPT_ACTIVE" || "$old" == 0 ]] || left_out=" ($old with no commit in the last $PROMPT_ACTIVE days left out)"
  local again="flowkit prompt hooks $root${PROMPT_ACTIVE:+ --active $PROMPT_ACTIVE}"
  if [[ "$n" == 0 && "$nws" == 0 ]]; then
    echo "-- prompt hooks: nothing left to wire under $root$left_out"
    return 0
  fi
  echo "-- prompt hooks: $n repo(s) and $nws workspace root(s) to wire under $root$left_out"
  echo "-- paste the block below to an agent; re-run this command to see what is left"
  echo ""
  echo "Wire flowkit's git hooks (lefthook + gitleaks) under $root. Paths are relative to it."
  if [[ "$n" -gt 0 ]]; then
    echo ""
    echo "Repos, one at a time, most recent first:"
    { printf 'repo\tlast commit\tnote\n'; printf '%s' "$repos" | LC_ALL=C sort -t $'\t' -k2,2r; } | fk_table "  "
    cat <<'BRIEF'

For each repo:
1. cd into it and read its CLAUDE.md or AGENTS.md: how changes land there (straight to main,
   or a branch and a PR) and whether other people commit to it.
2. Start from a clean work tree on the default branch. If it is dirty or on another branch,
   skip it and say why; do not stash, reset or switch branches.
3. Run `flowkit hooks`, or `flowkit hooks --team` when other people commit to the repo (ask
   when unsure). Do what the agent block at the end of its output lists. A repo noted "has
   its own lefthook config" keeps its own jobs: check they are still there afterwards.
4. Run `flowkit hooks --verify`. It must exit 0; a failure means the hooks are not active:
   report its lines, do not work around them.
5. Commit what step 3 left to track, the way the repo takes changes. Never --no-verify or
   LEFTHOOK=0.
BRIEF
  fi
  if [[ "$nws" -gt 0 ]]; then
    echo ""
    echo "Workspace roots (they hold sub-repos; do not run flowkit hooks there) with no lock-root job:"
    printf '%s' "$roots"
    echo "In each, run \`flowkit workspace-health\` and add the lock-root job it names, through the root's own flow."
  fi
  echo ""
  echo "Report one row per repo or root: path, verify (pass or fail), commit or PR, or skipped and why."
  echo "Done when \`$again\` lists none of them."
}
