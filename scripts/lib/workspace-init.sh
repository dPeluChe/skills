# shellcheck shell=bash
# shellcheck disable=SC2154  # globals (SCRIPT_DIR, PROBLEMS) come from install.sh
# workspace init: start a workspace root from scripts/templates/workspace, install its lock and
# prove it with the hook git runs. Writes only missing files; one it finds is kept and named.
# Guide: docs/GUIDES/WORKSPACE.md

wi_write() { # $1 = root, $2 = template, $3 = dest, $4 = name
  if [[ -e "$1/$3" ]]; then note "-> kept $3 (exists)"; return 0; fi
  sed "s/__NAME__/$4/g" "$SCRIPT_DIR/templates/workspace/$2" > "$1/$3"
  [[ "$3" != *.sh ]] || chmod +x "$1/$3"
  note "-> wrote $3"
}

lock_root_canary() { # $1 = root. Each probe stages one file in a temp index and runs the hook git runs
  local root="$1" gitdir hookfile tmpidx rc=0 probe_file="flowkit-lock-canary.txt"
  gitdir="$(git -C "$root" rev-parse --absolute-git-dir)"
  hookfile="$(effective_hooks_dir "$root")/pre-commit"
  [[ -x "$hookfile" ]] || { bad "lock-root canary: git runs no pre-commit hook at $root"; return 1; }
  tmpidx="$gitdir/flowkit-lock-canary-index.$$"
  # staged = disk: lefthook stashes a partly staged file, and with no commit yet it cannot
  probe() { # $1 = file, $2 = WORKSPACE_INDEX value -> pass | lock (lock-root failed) | same (nothing staged) | other
    local blob out
    rm -f "$tmpidx"
    blob="$(git -C "$root" hash-object -w -- "$1")" || { echo other; return 0; }
    ( cd "$root" && { GIT_INDEX_FILE="$tmpidx" git read-tree HEAD 2>/dev/null || GIT_INDEX_FILE="$tmpidx" git read-tree --empty; } \
      && GIT_INDEX_FILE="$tmpidx" git update-index --add --cacheinfo "100644,$blob,$1" ) >/dev/null 2>&1 || { echo other; return 0; }
    # lefthook skips a hook with nothing staged, as git refuses an empty commit: no verdict then
    [[ -n "$(cd "$root" && GIT_INDEX_FILE="$tmpidx" git diff --cached --name-only)" ]] || { echo same; return 0; }
    if out="$(cd "$root" && env -u WORKSPACE_INDEX ${2:+WORKSPACE_INDEX=$2} GIT_INDEX_FILE="$tmpidx" "$hookfile" 2>&1)"; then echo pass
    elif grep -q 'lock-root' <<<"$out"; then echo lock
    else echo other; fi
  }
  [[ ! -e "$root/$probe_file" ]] || { bad "lock-root canary: $probe_file already exists at the root; move it and re-run"; return 1; }
  printf 'flowkit lock canary\n' > "$root/$probe_file"
  case "$(probe "$probe_file" "")" in
    lock) note "ok lock-root canary: a commit without WORKSPACE_INDEX=1 is rejected" ;;
    pass) bad "lock-root canary: a commit at the root without WORKSPACE_INDEX=1 goes through"; rc=1 ;;
    *) bad "lock-root canary: the hook failed, but not in the lock-root job"; rc=1 ;;
  esac
  case "$(probe "$probe_file" 1)" in
    lock) note "ok lock-root canary: a path outside .workspace-allowed is rejected even with WORKSPACE_INDEX=1" ;;
    pass) bad "lock-root canary: WORKSPACE_INDEX=1 commits a path outside .workspace-allowed"; rc=1 ;;
    *) bad "lock-root canary: the hook failed on an outside path, but not in the lock-root job"; rc=1 ;;
  esac
  case "$(probe .workspace-allowed 1)" in
    pass) note "ok lock-root canary: WORKSPACE_INDEX=1 commits an allowed path" ;;
    same) note "   lock-root canary: escape probe not run (.workspace-allowed is committed as is)" ;;
    *) bad "lock-root canary: WORKSPACE_INDEX=1 cannot commit .workspace-allowed itself"; rc=1 ;;
  esac
  rm -f "$tmpidx" "$root/$probe_file"
  return "$rc"
}

run_workspace_init() { # $1 = name, $2 = dir
  local name="$1" root top c slug
  [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || die "workspace init: name must be letters, digits, . _ - (got: $name)"
  root="$(mkdir -p "$2" && cd "$2" && pwd -P)" || die "workspace init: cannot use $2"
  top="$(git -C "$root" rev-parse --show-toplevel 2>/dev/null || true)"
  if [[ -z "$top" ]]; then git -C "$root" init -q; note "-> git init $root"
  elif [[ "$(cd "$top" && pwd -P)" != "$root" ]]; then die "workspace init: $root is inside the repo $top; a workspace root is its own repo"
  elif [[ -n "$(lefthook_cfg_files "$root")" ]]; then die "workspace init: $root has flowkit's central hooks; a workspace root takes only its lock"
  fi
  echo "-- workspace init: $name ($root)"
  wi_write "$root" gitignore.tmpl .gitignore "$name"
  wi_write "$root" workspace-allowed.tmpl .workspace-allowed "$name"
  if [[ ! -e "$root/repos.txt" ]]; then
    wi_write "$root" repos.txt.tmpl repos.txt "$name"
    while IFS= read -r c; do
      slug="$(_wh_slug "$(git -C "$c" remote get-url origin 2>/dev/null || true)")"
      printf '%s %s\n' "${c##*/}" "$slug" >> "$root/repos.txt"
      note "   repos.txt: ${c##*/} ${slug:-(no origin remote: add it)}"
    done < <(list_child_repos "$root")
  else note "-> kept repos.txt (exists)"; fi
  wi_write "$root" lefthook.yml.tmpl lefthook.yml "$name"
  wi_write "$root" Makefile.tmpl Makefile "$name"
  wi_write "$root" setup.sh.tmpl setup.sh "$name"
  wi_write "$root" README.md.tmpl README.md "$name"
  wi_write "$root" CLAUDE.md.tmpl CLAUDE.md "$name"

  if ! lock_root_job "$root"; then
    bad "lefthook.yml exists without a lock-root job: add the job from $SCRIPT_DIR/templates/workspace/lefthook.yml.tmpl, then re-run"
    problem_summary; return 1
  fi
  wire_root_lock "$root"
  [[ "$PROBLEMS" -gt 0 ]] || lock_root_canary "$root" || true
  if [[ "$PROBLEMS" -gt 0 ]]; then problem_summary; return 1; fi
  echo "-- workspace ready. Next: list the sub-repos in repos.txt, make setup, then"
  echo "   git add -A && WORKSPACE_INDEX=1 git commit -m \"workspace index\""
}
