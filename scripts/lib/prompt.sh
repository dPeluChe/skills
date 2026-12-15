# shellcheck shell=bash
# shellcheck disable=SC2154  # globals (REPIN_DIR, REPO_DIR) come from install.sh
# prompt hooks: the agent working in ONE repo, or one workspace and its direct sub-repos, runs it
# and reads back the hooks state plus its own next steps. Never a whole tree: one agent per
# project. Re-running it in the same place is the check. Read-only. Guide: docs/GUIDES/HOOKS.md

# shellcheck disable=SC2016  # backticks are literal text for the agent, not expansions
PH_STEPS='1. Read its CLAUDE.md or AGENTS.md: how changes land there (straight to main, or a
   branch and a PR) and whether other people commit to it.
2. Start from a clean work tree on the default branch. If it is dirty or on another branch,
   stop and say why; do not stash, reset or switch branches.
3. Run `flowkit hooks`, or `flowkit hooks --team` when other people commit to the repo (ask
   when unsure). Do what the agent block at the end of its output lists. If the repo had its
   own lefthook config, check its own jobs are still there afterwards.
4. Run `flowkit hooks --verify`. It must exit 0; a failure means the hooks are not active:
   report its lines, do not work around them.
5. Commit what step 3 left to track, the way the repo takes changes. Never --no-verify or
   LEFTHOOK=0.'

ph_pin_note() { # $1 = repo, $2 = its config files -> what to do about the pin, "-" when every file is current
  local f
  for f in $2; do
    hooks_pin_state "$1/$f"
    if [[ "$PIN_CUR" == main && -n "$HOOKS_LATEST" ]]; then echo "follows main: flowkit upgrade --repin pins $HOOKS_LATEST"; return 0
    elif [[ "$PIN_STATE" == behind ]]; then echo "$HOOKS_LATEST is out: flowkit upgrade --repin"; return 0; fi
  done
  echo "-"
}

ph_state() { # $1 = repo -> "<hooks state>\t<last commit>\t<note>"
  local line
  line="$(ra_last_commit "$1")"
  case "$RA_KIND" in
    wired) printf '%s\t%s\t%s\n' "$(ra_pins "$1" "$RA_CFGS")" "${line#* }" "$(ph_pin_note "$1" "$RA_CFGS")" ;;
    workspace) printf 'workspace\t%s\trun flowkit prompt hooks inside it\n' "${line#* }" ;;
    *) printf 'not wired\t%s\t%s\n' "${line#* }" \
         "$(lefthook_any_cfg "$1" && echo "has its own lefthook config" || echo -)" ;;
  esac
}

ph_close() { # $1 = what to report, $2 = the re-run that says it is done
  echo ""
  echo "Report $1: verify (pass or fail), commit or PR, or skipped and why."
  echo "Done when \`$2\` says nothing to do here."
}

run_prompt_hooks() {
  local root self key c rows="" todo=0 total=0 qroot state pins note
  root="$(git -C "${REPIN_DIR:-.}" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x prompt hooks: not inside a git repo: ${REPIN_DIR:-.} (run it in the repo or workspace the agent works in)" >&2; return 2; }
  self="$(cd "$REPO_DIR" && pwd -P)"; key="$(remote_key)"
  printf -v qroot '%q' "$root"
  export GIT_OPTIONAL_LOCKS=0
  ra_kind "$root" "$self" "$key"
  # load in this shell, and only for a wired repo: ph_state runs in a subshell that would refetch

  case "$RA_KIND" in
    skills) echo "-- prompt hooks: this is the skills repo; its hooks come from its own working tree"; return 0 ;;
    wired)
      load_hooks_tags
      IFS=$'\t' read -r pins _ note <<<"$(ph_state "$root")"
      echo "-- prompt hooks: $root is wired (pin $pins); $([[ "$note" == - ]] && echo "nothing to do" || echo "$note"). Check it runs: flowkit hooks --verify"
      return 0 ;;
    unwired)
      echo "-- prompt hooks: $root is not wired: no lefthook config names flowkit's hooks"
      echo ""
      echo "Next steps for the agent in this repo (only this repo), then report back:"
      printf '%s\n' "$PH_STEPS"
      ph_close "for this repo" "flowkit prompt hooks"
      return 0 ;;
  esac

  # a workspace: its root and its direct sub-repos, nothing deeper
  local locked="$RA_LOCKED" children="$RA_CHILDREN"
  while IFS= read -r c; do
    [[ -n "$c" ]] || continue
    ra_kind "$c" "$self" "$key"
    [[ "$RA_KIND" == skills ]] && continue
    [[ "$RA_KIND" == wired ]] && load_hooks_tags
    state="$(ph_state "$c")"
    [[ "$state" == "not wired"* ]] && todo=$((todo + 1))
    rows="${rows}${c##*/}"$'\t'"${state}"$'\n'; total=$((total + 1))
  done <<< "$children"

  if [[ "$total" == 0 ]]; then
    echo "-- prompt hooks: workspace $root: empty (no sub-repos cloned yet); root lock-root job: $locked"
  else
    echo "-- prompt hooks: workspace $root: $todo of $total sub-repo(s) not wired; root lock-root job: $locked"
    { printf 'sub-repo\thooks\tlast commit\tnote\n'; printf '%s' "$rows"; } | fk_table "  "
  fi
  if [[ "$todo" == 0 && "$locked" == active ]]; then echo "-- nothing to do here"; return 0; fi
  echo ""
  echo "Next steps for the agent in this workspace (only this workspace and the sub-repos above, one at a time), then report back:"
  if [[ "$todo" -gt 0 ]]; then
    echo ""
    echo "In each sub-repo marked \"not wired\", cd into it and:"
    printf '%s\n' "$PH_STEPS"
  fi
  if [[ "$locked" == inactive ]]; then
    echo ""
    echo "The root has a lock-root job, but git runs no pre-commit stub for it: a commit at the root is not stopped."
    echo "Run \`flowkit hooks --lock-root\` at the root (it installs only that stub), then \`flowkit workspace-health\`."
  elif [[ "$locked" != active ]]; then
    echo ""
    echo "This is a workspace root, so do not run flowkit hooks there: it has no lock-root job."
    echo "Run \`flowkit workspace init <name>\` at the root (it keeps files that exist and writes the job only into a"
    echo "new lefthook.yml), or add the job \`flowkit workspace-health\` names through the root's own flow."
  fi
  ph_close "one row per sub-repo you touched (and the root)" "flowkit prompt hooks $qroot"
}

# prompt tools: the agent in ONE repo (or workspace) reads back the work its sessions, of every
# agent, keep rewriting, and its next steps. Read-only. Logic in tools_scan.py (python3 -I).
run_prompt_tools() {
  local root
  root="$(git -C "${REPIN_DIR:-.}" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x prompt tools: not inside a git repo: ${REPIN_DIR:-.} (run it in the repo or workspace the agent works in)" >&2; return 2; }
  command -v python3 >/dev/null 2>&1 || { echo "-- prompt tools: not run: needs python3"; return 2; }
  python3 -I "$SCRIPT_DIR/lib/tools_scan.py" "$(cd "$root" && pwd -P)" "${FLOWKIT_AGENT_HOME:-$HOME}" "${PROMPT_DAYS:-60}"
}
