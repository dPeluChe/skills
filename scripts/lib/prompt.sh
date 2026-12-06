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

ph_pin_note() { # $1 = repo, $2 = its config files -> what to do about the pin, "-" when current
  hooks_pin_state "$1/${2%%$'\n'*}"
  if [[ "$PIN_CUR" == main && -n "$HOOKS_LATEST" ]]; then echo "follows main: flowkit upgrade --repin pins $HOOKS_LATEST"
  elif [[ "$PIN_STATE" == behind ]]; then echo "$HOOKS_LATEST is out: flowkit upgrade --repin"
  else echo "-"; fi
}

ph_state() { # $1 = repo -> "<hooks state>\t<last commit>\t<note>" for one sub-repo
  local line
  line="$(ra_last_commit "$1")"
  case "$RA_KIND" in
    wired) printf '%s\t%s\t%s\n' "$(ra_pins "$1" "$RA_CFGS")" "${line#* }" "$(ph_pin_note "$1" "$RA_CFGS")" ;;
    workspace) printf 'workspace\t%s\trun flowkit prompt hooks inside it\n' "${line#* }" ;;
    *) printf 'not wired\t%s\t%s\n' "${line#* }" \
         "$([[ -f "$1/lefthook.yml" || -f "$1/lefthook-local.yml" ]] && echo "has its own lefthook config" || echo -)" ;;
  esac
}

run_prompt_hooks() {
  local root self key c rows="" todo=0 total=0 qroot
  root="$(git -C "${REPIN_DIR:-.}" rev-parse --show-toplevel 2>/dev/null)" \
    || { echo "x prompt hooks: not inside a git repo: ${REPIN_DIR:-.} (run it in the repo or workspace the agent works in)" >&2; return 2; }
  self="$(cd "$REPO_DIR" && pwd -P)"; key="$(remote_key)"
  printf -v qroot '%q' "$root"
  export GIT_OPTIONAL_LOCKS=0
  ra_kind "$root" "$self" "$key"

  case "$RA_KIND" in
    skills) echo "-- prompt hooks: this is the skills repo; its hooks come from its own working tree"; return 0 ;;
    wired)
      local note; note="$(ph_pin_note "$root" "$RA_CFGS")"
      echo "-- prompt hooks: $root is wired (pin $(ra_pins "$root" "$RA_CFGS"))$([[ "$note" == - ]] && echo "; nothing to do" || echo "; $note"). Check it runs: flowkit hooks --verify"
      return 0 ;;
    unwired)
      echo "-- prompt hooks: $root is not wired: no lefthook config names flowkit's hooks"
      echo ""
      echo "Next steps for the agent in this repo (only this repo), then report back:"
      printf '%s\n' "$PH_STEPS"
      echo ""
      echo "Report: verify (pass or fail), the commit or PR, or where you stopped and why."
      echo "Done when \`flowkit prompt hooks\` run here says the repo is wired."
      return 0 ;;
  esac

  # a workspace: its root and its direct sub-repos, nothing deeper
  local locked="$RA_LOCKED" state
  while IFS= read -r c; do
    ra_kind "$c" "$self" "$key"
    [[ "$RA_KIND" == skills ]] && continue
    state="$(ph_state "$c")"
    [[ "$state" == "not wired"* ]] && todo=$((todo + 1))
    rows="${rows}${c##*/}"$'\t'"${state}"$'\n'; total=$((total + 1))
  done < <(list_child_repos "$root")

  echo "-- prompt hooks: workspace $root: $todo of $total sub-repo(s) not wired; root lock-root job: $locked"
  if [[ "$todo" == 0 && "$locked" == yes ]]; then
    { printf 'sub-repo\thooks\tlast commit\tnote\n'; printf '%s' "$rows"; } | fk_table "  "
    echo "-- nothing to do here"
    return 0
  fi
  { printf 'sub-repo\thooks\tlast commit\tnote\n'; printf '%s' "$rows"; } | fk_table "  "
  echo ""
  echo "Next steps for the agent in this workspace (only this workspace and the sub-repos above, one at a time), then report back:"
  if [[ "$todo" -gt 0 ]]; then
    echo ""
    echo "In each sub-repo marked \"not wired\", cd into it and:"
    printf '%s\n' "$PH_STEPS"
  fi
  if [[ "$locked" != yes ]]; then
    echo ""
    echo "The root holds sub-repos, so do not run flowkit hooks there: it has no lock-root job."
    echo "Run \`flowkit workspace-health\` at the root and add the lock-root job it names, through the root's own flow."
  fi
  echo ""
  echo "Report one row per sub-repo you touched (and the root): verify (pass or fail), commit or PR, or skipped and why."
  echo "Done when \`flowkit prompt hooks $qroot\` says nothing to do here."
}
