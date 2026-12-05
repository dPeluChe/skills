# shellcheck shell=bash
# shellcheck disable=SC2154,SC2034  # globals come from install.sh/util.sh; HOOKS_TAG* feed repo-wire.sh
# ── notice (--notice): one line per pending update, for the SessionStart hook ──
# Sourced by scripts/install.sh; never executed directly. Behavior: docs/GUIDES/HOOKS.md (Harness hooks)

NOTICE_TTL=86400

skills_clone_state() { # $1 = clone; local refs only -> SK_BEHIND, SK_LOCAL_VER, SK_REMOTE_VER
  SK_BEHIND="$(git -C "$1" rev-list --count HEAD..origin/main 2>/dev/null)" || return 1
  SK_LOCAL_VER="$(cat "$1/VERSION" 2>/dev/null || true)"
  SK_REMOTE_VER="$(git -C "$1" show origin/main:VERSION 2>/dev/null || true)"
}

skills_behind_msg() { # after skills_clone_state with SK_BEHIND > 0
  if [[ -n "$SK_REMOTE_VER" && -n "$SK_LOCAL_VER" && "$SK_REMOTE_VER" != "$SK_LOCAL_VER" ]] \
     && ver_ge "$SK_REMOTE_VER" "$SK_LOCAL_VER"; then
    echo "skills $SK_REMOTE_VER is out (you have $SK_LOCAL_VER)"
  else
    echo "skills clone is $SK_BEHIND commit(s) behind origin/main"
  fi
}

git_common_dir() { # $1 = repo or worktree -> its shared .git dir, physical path
  ( cd "$1" && cd "$(git rev-parse --git-common-dir)" && pwd -P )
}

notice_due() { # $1 = stamp file holding the epoch of the last check; 0 when older than the TTL
  local last now
  last="$(cat "$1" 2>/dev/null || true)"
  [[ "$last" =~ ^[0-9]+$ ]] || return 0
  now="$(date +%s)"
  (( now - last >= NOTICE_TTL ))
}

notice_refresh() { # $1 = clone, $2 = cache dir; runs detached from the session
  local clone="$1" dir="$2" lock="$2/notice.lock" now ssh
  mkdir -p "$dir" || return 0
  # a lock left by a killed refresh must not block every later check
  find "$lock" -maxdepth 0 -mmin +10 -exec rmdir {} \; 2>/dev/null
  mkdir "$lock" 2>/dev/null || return 0
  now="$(date +%s)"
  ssh="$(git -C "$clone" config core.sshCommand 2>/dev/null || true)"
  GIT_TERMINAL_PROMPT=0 GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=20 \
    GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-${ssh:-ssh -o BatchMode=yes -o ConnectTimeout=10}}" \
    git -C "$clone" fetch --quiet --tags origin
  # stamped even when offline: one network attempt per TTL, never one per session start
  printf '%s\n' "$now" > "$dir/notice-checked"
  rmdir "$lock"
}

run_notice() { # silent on any error: a session start must never see a failure
  set +e +o pipefail
  exec 2>/dev/null
  local clone="${FLOWKIT_SKILLS_CLONE:-$REPO_DIR}" dir root f
  dir="${XDG_CACHE_HOME:-$HOME/.cache}/flowkit"
  root="$(git -C "${CLAUDE_PROJECT_DIR:-$PWD}" rev-parse --show-toplevel)" || exit 0
  [[ -n "$root" ]] || exit 0
  git -C "$clone" rev-parse --git-dir >/dev/null || exit 0
  if notice_due "$dir/notice-checked"; then
    ( notice_refresh "$clone" "$dir" ) </dev/null >/dev/null 2>&1 &
  fi

  if skills_clone_state "$clone" && [[ "$SK_BEHIND" =~ ^[1-9] ]]; then
    echo "flowkit: $(skills_behind_msg): cd $clone && git pull && make install"
  fi

  # the clone (or a worktree of it) runs its own tree, never a pin
  [[ "$(git_common_dir "$root")" == "$(git_common_dir "$clone")" ]] && exit 0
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
