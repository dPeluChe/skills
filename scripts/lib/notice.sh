# shellcheck shell=bash
# shellcheck disable=SC2154,SC2034  # globals come from install.sh/util.sh; HOOKS_TAG* feed repo-wire.sh
# ── notice (--notice): one line per pending update, for the SessionStart hook ──
# Sourced by scripts/install.sh; never executed directly. Behavior: docs/GUIDES/HOOKS.md (Harness hooks)

NOTICE_TTL=86400

skills_clone_state() { # $1 = clone; local refs only -> SK_BEHIND, SK_LOCAL_VER, SK_REMOTE_VER (when behind)
  SK_BEHIND="$(git -C "$1" rev-list --count HEAD..origin/main 2>/dev/null)" || return 1
  SK_LOCAL_VER="" SK_REMOTE_VER=""
  [[ "$SK_BEHIND" == 0 ]] && return 0
  SK_LOCAL_VER="$(< "$1/VERSION")" 2>/dev/null || true
  SK_REMOTE_VER="$(git -C "$1" show origin/main:VERSION 2>/dev/null || true)"
  # the line reaches the agent's context: a VERSION that is not a bare version is never echoed
  is_version "$SK_LOCAL_VER" || SK_LOCAL_VER=""
  is_version "$SK_REMOTE_VER" || SK_REMOTE_VER=""
}

skills_behind_msg() { # after skills_clone_state with SK_BEHIND > 0
  if [[ -n "$SK_REMOTE_VER" && -n "$SK_LOCAL_VER" && "$SK_REMOTE_VER" != "$SK_LOCAL_VER" ]] \
     && ver_ge "$SK_REMOTE_VER" "$SK_LOCAL_VER"; then
    echo "skills $SK_REMOTE_VER is out (you have $SK_LOCAL_VER)"
  else
    echo "skills clone is $SK_BEHIND commit(s) behind origin/main"
  fi
}

notice_due() { # $1 = stamp file holding the epoch of the last check; 0 when older than the TTL
  local last=""
  [[ -f "$1" ]] && last="$(< "$1")"
  NOTICE_NOW="$(date +%s)"
  [[ "$last" =~ ^[0-9]+$ ]] || return 0
  (( NOTICE_NOW - last >= NOTICE_TTL ))
}

notice_fetch() { # $1 = clone; runs detached, its outcome is read by the next session
  local ssh
  ssh="$(git -C "$1" config core.sshCommand 2>/dev/null || true)"
  GIT_TERMINAL_PROMPT=0 GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=20 \
    GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-${ssh:-ssh -o BatchMode=yes -o ConnectTimeout=10}}" \
    git -C "$1" fetch --quiet --tags origin
}

run_notice() { # silent on any error: a session start must never see a failure
  set +e +o pipefail
  exec 2>/dev/null
  local clone="${FLOWKIT_SKILLS_CLONE:-$REPO_DIR}" dir common out root f q
  dir="${XDG_CACHE_HOME:-$HOME/.cache}/flowkit"
  common="$(git -C "$clone" rev-parse --path-format=absolute --git-common-dir)" || exit 0
  # stamped before the fetch: the stamp alone keeps it to one attempt per TTL, offline too
  if notice_due "$dir/notice-checked" && mkdir -p "$dir" \
     && printf '%s\n' "$NOTICE_NOW" > "$dir/notice-checked"; then
    ( notice_fetch "$clone" ) </dev/null >/dev/null 2>&1 &
  fi

  if skills_clone_state "$clone" && [[ "$SK_BEHIND" =~ ^[1-9] ]]; then
    printf -v q '%q' "$clone"
    echo "flowkit: $(skills_behind_msg): cd $q && git pull && make install"
  fi

  local gw
  gw="$(global_hookspath_status)"
  [[ "$gw" == broken:* ]] \
    && echo "flowkit: global git hook wrapper(s) replaced for: ${gw#broken:}, so per-repo hooks do not run: flowkit hooks --restore-wrappers"

  out="$(git -C "${CLAUDE_PROJECT_DIR:-$PWD}" rev-parse --path-format=absolute --show-toplevel --git-common-dir)" || exit 0
  root="${out%%$'\n'*}"
  # the clone (or a worktree of it) runs its own tree, never a pin
  [[ -n "$root" && "${out#*$'\n'}" != "$common" ]] || exit 0
  HOOKS_TAGS_LOCAL=1; HOOKS_TAG_SRC="$clone"
  for f in $(lefthook_cfg_files "$root"); do
    hooks_pin_state "$root/$f"
    # a main or default ref follows main: nothing to move
    if [[ "$PIN_STATE" == behind && "$PIN_CUR" == hooks-v* ]]; then
      echo "flowkit: this repo pins $PIN_CUR, $HOOKS_LATEST is out: flowkit upgrade --repin"
      break
    fi
  done
  exit 0
}
