# shellcheck shell=bash
# shellcheck disable=SC2154  # globals (TARGET_REPO, CLAUDE_SETTINGS, ...) come from install.sh
# ── lifecycle: unhook, about, harness guards, upgrade ──────────────────────
# Sourced by scripts/install.sh (the entrypoint); never executed directly.

# ── unhook (--unhook <path>): clean removal of OUR wiring from one repo ─────
run_unhook() {
  local target gitdir ehp d f rel base line
  local removed=()
  target="$(cd "$TARGET_REPO" 2>/dev/null && pwd)" || die "not a directory: $TARGET_REPO"
  git -C "$target" rev-parse --git-dir >/dev/null 2>&1 || die "not a git repo: $target"
  gitdir="$(git -C "$target" rev-parse --absolute-git-dir)"
  ehp="$(effective_hooks_dir "$target")"

  # lefthook stubs: effective hooksPath + .git/hooks. Tracked files that
  # mention lefthook (a project-owned delegation) are respected with a notice.
  local dirs=("$gitdir/hooks")
  if [[ "$ehp" != "$gitdir/hooks" ]]; then
    case "$ehp" in
      "$target"/*|"$gitdir"/*) dirs+=("$ehp") ;;
      *) note "! effective hooksPath ($ehp) lives outside this repo (shared by others) -- not touched" ;;
    esac
  fi
  for d in "${dirs[@]}"; do
    for f in "$d"/*; do
      [[ -f "$f" ]] || continue
      grep -q lefthook "$f" 2>/dev/null || continue
      case "$f" in
        "$gitdir"/*) ;;
        "$target"/*)
          rel="${f#"$target"/}"
          if git -C "$target" ls-files --error-unmatch "$rel" >/dev/null 2>&1; then
            note "! $rel is TRACKED and mentions lefthook -- left in place (remove the delegation line via PR if unwanted)"
            continue
          fi
          ;;
      esac
      rm -f "$f"
      removed+=("lefthook stub|$f")
    done
  done

  # OUR config files: only the ones referencing our remote AND untracked.
  for base in lefthook.yml lefthook-local.yml; do
    f="$target/$base"
    [[ -f "$f" ]] || continue
    if git -C "$target" ls-files --error-unmatch "$base" >/dev/null 2>&1; then
      note "! $base is tracked (project-owned) -- left in place"
    elif grep -qF "$(remote_key)" "$f"; then
      rm -f "$f"
      removed+=("our config|$f")
    else
      note "! $base does not reference $REMOTE_URL (not ours) -- left in place"
    fi
  done

  f="$target/.claude/skills/steward/SKILL.md"
  if [[ -f "$f" ]] && grep -qF "$STEWARD_MARK" "$f" \
     && ! git -C "$target" ls-files --error-unmatch "$f" >/dev/null 2>&1; then
    rm -f "$f"; rmdir "$target/.claude/skills/steward" "$target/.claude/skills" "$target/.claude" 2>/dev/null || true
    removed+=("our watch instructions|$f")
  fi

  # OUR .git/info/exclude entries (written by wiring).
  for line in "lefthook.yml" "CLAUDE.local.md" ".gitleaks-baseline.json" ".claude/skills/steward/SKILL.md"; do
    if exclude_remove "$target" "$line"; then
      removed+=("exclude entry|$line (.git/info/exclude)")
    fi
  done

  echo ""
  # the local core.hooksPath pin we add when a GLOBAL hooksPath is in play: only
  # ours (it points at this repo's own .git/hooks), never a project-owned one
  if [[ "$(git -C "$target" config --local --get core.hooksPath 2>/dev/null)" == "$gitdir/hooks" ]]; then
    git -C "$target" config --unset core.hooksPath 2>/dev/null \
      && removed+=("local core.hooksPath pin")
  fi

  echo "-- unhook report ($target)"
  if [[ "${#removed[@]}" -eq 0 ]]; then
    echo "  nothing to remove -- repo was not wired (or already clean)"
  else
    printf '  %-16s %s\n' "removed" "what"
    printf '  %-16s %s\n' "-------" "----"
    for f in "${removed[@]}"; do
      printf '  %-16s %s\n' "${f%%|*}" "${f##*|}"
    done
  fi
  exit 0
}

# -- about (--about): orientation for agents landing cold on a repo -----------
run_about() {
  echo "$(flowkit_version) -- manager for the skills + hooks + flow layer (github.com/dPeluChe/skills)"
  cat <<'EOF'

Four layers keep agent-driven work consistent and safe:
  1. harness guards    Claude Code PreToolUse hooks (git-guard, secret-guard) + SessionStart notice
  2. git hooks         centralized lefthook config fetched from this repo
  3. preship gates    lint/build/test read from '## preship config' in CLAUDE.md
  4. CI backstop       the same checks re-run server-side

Each repo's commands live in the '## preship config' block of its CLAUDE.md.
EOF
  git rev-parse --show-toplevel >/dev/null 2>&1 || exit 0

  local root name hooks_mode="none" baseline="none" ship="absent" flow="no" pointer="no AGENTS.md"
  local guards="not installed" n ehp gitdir f orphan=0
  root="$(git rev-parse --show-toplevel)"
  name="$(basename "$root")"
  if git -C "$root" ls-files --error-unmatch lefthook.yml >/dev/null 2>&1; then
    hooks_mode="lefthook.yml (committed)"
  elif [[ -f "$root/lefthook-local.yml" ]]; then
    hooks_mode="lefthook-local.yml (personal)"
  elif [[ -f "$root/lefthook.yml" ]] && git -C "$root" check-ignore -q lefthook.yml 2>/dev/null; then
    hooks_mode="lefthook.yml (personal, ignored)"
  elif [[ -f "$root/lefthook.yml" ]]; then
    hooks_mode="lefthook.yml (untracked)"
  fi
  if [[ -f "$root/.gitleaks-baseline.json" ]]; then
    n="$(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))))' \
      "$root/.gitleaks-baseline.json" 2>/dev/null || echo "?")"
    baseline="present, $n findings grandfathered"
  fi
  if grep -qE '^## (pre)?ship config' "$root/CLAUDE.md" 2>/dev/null; then
    if ship_config_has_todos "$root/CLAUDE.md"; then
      ship="present (TODOs pending)"
    else
      ship="present"
    fi
  fi
  if grep -qxF "$FLOW_IMPORT" "$root/CLAUDE.md" "$root/CLAUDE.local.md" 2>/dev/null; then flow="yes"
  elif grep -qxF "$FLOW_IMPORT_OLD" "$root/CLAUDE.md" "$root/CLAUDE.local.md" 2>/dev/null; then flow="old name"
  fi
  if [[ -f "$root/AGENTS.md" ]]; then
    pointer="no"; grep -qxF "$FLOW_POINTER" "$root/AGENTS.md" && pointer="yes"
  fi
  if grep -qF 'hooks-harness/git-guard.sh' "$CLAUDE_SETTINGS" 2>/dev/null \
     && grep -qF 'hooks-harness/secret-guard.sh' "$CLAUDE_SETTINGS" 2>/dev/null; then
    guards="installed"
  fi
  # orphan stubs: lefthook hook files present with no config at all --
  # every push errors out; unhook is the way out (same advice as --verify)
  if ! lefthook_any_cfg "$root"; then
    ehp="$(effective_hooks_dir "$root")"
    gitdir="$(git -C "$root" rev-parse --absolute-git-dir)"
    for f in "$ehp"/* "$gitdir"/hooks/*; do
      [[ -f "$f" ]] && grep -q lefthook "$f" 2>/dev/null && { orphan=1; break; }
    done
  fi
  echo ""
  echo "This repo ($name):"
  echo "  hooks mode:      $hooks_mode"
  echo "  baseline:        $baseline"
  echo "  preship config:  $ship"
  echo "  FLOW import:     $flow"
  echo "  FLOW in AGENTS:  $pointer"
  echo "  harness guards:  $guards"
  if [[ "$orphan" == 1 ]]; then
    echo "  orphan stubs:    lefthook stubs with NO config -- pushes will fail; run: flowkit unhook"
  fi
  # Read-only advice: what to do next, derived from the state above -- so an agent
  # can READ the guidance here (about NEVER writes) instead of running `flowkit
  # hooks` just to see the "copy below" block, which wires + builds a baseline.
  local -a nxt=(); local item
  [[ "$hooks_mode" == "none" && "$orphan" != 1 ]] && nxt+=("hooks not wired -- run: flowkit hooks")
  [[ "$ship" == "absent" ]] && nxt+=("no '## preship config' in CLAUDE.md -- flowkit hooks stamps a lint/typecheck/build/test template to fill")
  [[ "$ship" == "present (TODOs pending)" ]] && nxt+=("fill the '## preship config' TODOs in CLAUDE.md (lint/typecheck/build/test)")
  [[ "$flow" == "no" ]] && nxt+=("FLOW import missing -- flowkit hooks adds '$FLOW_IMPORT'")
  [[ "$flow" == "old name" ]] && nxt+=("FLOW import uses the old name $FLOW_LEGACY -- flowkit hooks renames it to $FLOW_FILE")
  [[ "$flow" != "no" && "$pointer" == "no" ]] && nxt+=("only Claude gets the FLOW rules -- flowkit hooks adds this line to AGENTS.md (solo; with --team add it by PR): $FLOW_POINTER")
  [[ "$flow" != "no" && "$pointer" == "no AGENTS.md" ]] && nxt+=("only Claude gets the FLOW rules -- add an AGENTS.md, then flowkit hooks adds the pointer")
  [[ "$guards" == "not installed" ]] && nxt+=("harness guards off -- run: flowkit harness")
  if [[ "${#nxt[@]}" -gt 0 ]]; then
    echo ""
    echo "Suggested next (read-only -- this command never writes):"
    for item in ${nxt[@]+"${nxt[@]}"}; do echo "  - $item"; done
  fi
  exit 0
}

# ── Claude Code harness hooks (--harness): PreToolUse guards + SessionStart notice ──
# git-guard.sh (matcher Bash), secret-guard.sh (matcher Edit|Write|MultiEdit|NotebookEdit) and
# session-notice.sh (SessionStart, matcher startup|resume|clear) served through ~/.agents/hooks-harness and
# registered in ~/.claude/settings.json.

ensure_harness_link() {
  local src="$REPO_DIR/hooks/harness" link="$HARNESS_LINK"
  [[ -d "$src" ]] || { bad "hooks/harness missing from repo"; return 0; }
  if [[ -L "$link" && "$(readlink "$link")" == "$src" ]]; then
    [[ "$MODE" == "check" ]] || note "-> harness link ok  $link"
  elif [[ -e "$link" && ! -L "$link" ]]; then
    bad "$link exists and is not a symlink -- remove it to adopt"
  else
    [[ "$MODE" == "check" ]] && { bad "harness link missing/wrong ($link)"; return 0; }
    mkdir -p "$(dirname "$link")"
    rm -f "$link"; ln -s "$src" "$link"; note "-> harness linked  $link"
  fi
}

merge_harness_settings() { # merge (or, in check mode, audit) the 3 harness entries
  # in $CLAUDE_SETTINGS. Prints ADDED/PRESENT/MISSING lines; everything else in
  # the JSON is preserved verbatim. Backup to settings.json.bak before writing.
  python3 - "$CLAUDE_SETTINGS" "$MODE" <<'PY'
import json, os, shutil, sys

path, mode = sys.argv[1], sys.argv[2]
# (event, matcher, command, older matchers an install may still carry: migrated in place)
wanted = [
    ("PreToolUse", "Bash", "$HOME/.agents/hooks-harness/git-guard.sh", set()),
    ("PreToolUse", "Edit|Write|MultiEdit|NotebookEdit", "$HOME/.agents/hooks-harness/secret-guard.sh", {"Edit|Write"}),
    ("SessionStart", "startup|resume|clear", "$HOME/.agents/hooks-harness/session-notice.sh", {"startup"}),
]

data = {}
if os.path.exists(path):
    try:
        with open(path) as f:
            data = json.load(f)
    except ValueError:
        print(f"MALFORMED {path}")
        sys.exit(3)

added, present = [], []
for event, matcher, cmd, olds in wanted:
    pre = data.setdefault("hooks", {}).setdefault(event, [])
    entry = next((e for e in pre if e.get("matcher") == matcher), None)
    old = next((e for e in pre if e.get("matcher") in olds
                and any(h.get("command") == cmd for h in e.get("hooks", []))), None)
    if entry is None and old is not None:
        added.append(f"{matcher} -> {cmd} (was {old['matcher']})")
        if mode != "check":
            old["matcher"] = matcher
        continue
    if entry is not None and any(
        h.get("command") == cmd for h in entry.get("hooks", [])
    ):
        present.append(f"{matcher} -> {cmd}")
        continue
    if mode != "check":
        if entry is None:
            pre.append({"matcher": matcher,
                        "hooks": [{"type": "command", "command": cmd}]})
        else:
            entry.setdefault("hooks", []).append(
                {"type": "command", "command": cmd})
    added.append(f"{matcher} -> {cmd}")

if mode != "check" and added:
    if os.path.exists(path):
        shutil.copyfile(path, path + ".bak")
    else:
        os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    with open(path, "w") as f:
        json.dump(data, f, indent=2)
        f.write("\n")

for line in present:
    print("PRESENT " + line)
for line in added:
    print(("MISSING " if mode == "check" else "ADDED ") + line)
PY
}

install_harness() {
  ensure_harness_link
  local out rc=0
  out="$(merge_harness_settings)" || rc=$?
  if [[ "$rc" -ne 0 ]]; then
    bad "settings merge failed: ${out:-python3 error} -- fix $CLAUDE_SETTINGS and re-run"
  else
    local line
    while IFS= read -r line; do
      case "$line" in
        ADDED\ *)   note "-> settings: added        ${line#ADDED }" ;;
        PRESENT\ *) note "-> settings: already there ${line#PRESENT }" ;;
      esac
    done <<<"$out"
  fi
  if [[ "$PROBLEMS" -gt 0 ]]; then
    problem_summary
    exit 1
  fi
  echo "-- harness hooks wired ($CLAUDE_SETTINGS). New Claude Code sessions pick them up."
  exit 0
}

check_harness() { # --check: validate link + settings entries once installed;
  # a machine that never ran --harness stays green (opt-in feature).
  local src="$REPO_DIR/hooks/harness" link="$HARNESS_LINK" out line rc=0
  out="$(merge_harness_settings)" || rc=$?
  [[ "$rc" -eq 0 ]] || { bad "harness: could not read $CLAUDE_SETTINGS (${out:-python3 error})"; return 0; }
  local link_ok=0
  [[ -L "$link" && "$(readlink "$link")" == "$src" ]] && link_ok=1
  if [[ "$link_ok" -eq 0 && ! -e "$link" ]] && ! grep -q '^PRESENT' <<<"$out"; then
    note "- harness hooks not installed (optional -- run: flowkit harness)"
    return 0
  fi
  [[ "$link_ok" -eq 1 ]] || bad "harness link missing/wrong ($link)"
  local guards_ok=1 notice_ok=1
  while IFS= read -r line; do
    case "$line" in
      # the notice is a convenience: an install from before it warns, never fails
      MISSING\ *session-notice.sh*) notice_ok=0
        note "! harness settings entry missing: ${line#MISSING } -- run: flowkit harness" ;;
      MISSING\ *) guards_ok=0
        bad "harness settings entry missing: ${line#MISSING } -- run: flowkit harness" ;;
    esac
  done <<<"$out"
  if [[ "$guards_ok" -eq 1 && "$link_ok" -eq 1 ]]; then
    if [[ "$notice_ok" -eq 1 ]]; then note "ok harness hooks (link + 3 settings entries)"
    else note "ok harness guards (link + 2 settings entries)"; fi
  fi
}

# ── upgrade: versions vs minimums + this clone vs origin/main (--upgrade) ──
UPGRADE_PENDING=0; UPGRADE_OPTIONAL=0

upgrade_usage() {
  cat <<'USAGE'
usage: flowkit upgrade [--quiet|-q] [--repin [--dry-run]]
       flowkit upgrade --repin --all [DIR] [--active <days>] [--tag <hooks-vX.Y.Z>] [--md] [--apply]

  (none)              report lefthook/gitleaks versions and this skills clone against origin;
                      inside a wired repo, also its hooks pin, and refresh its lefthook remotes cache
  --repin             move this repo's pin to the newest hooks-v* tag: only the ref: line of our
                      remotes item in lefthook.yml (or lefthook-local.yml) changes, then the cache
                      refreshes; commit the file when it is tracked
  --repin --dry-run   say which ref: line would change, touch nothing (exit 1: still behind)
  --quiet, -q         print only what is not ok (notes, pending, the final line) and a repin to
                      commit; same exit code
  --repin --all [DIR] plan the move for every wired repo under DIR (a dry run by default);
                      --apply moves them, by commit or PR per the repo's policy

exit 1 only when something here needs action: a tool missing or below its minimum, the clone
behind origin, a pin behind the newest tag. A newer tool in brew is an optional note (exit 0).
Through a pipe the shell reports the last command's exit: use --quiet instead of | cat, or
read it with set -o pipefail or ${PIPESTATUS[0]}.
Details: docs/GUIDES/HOOKS.md (Pinning and promotion).
USAGE
}

report_tool_upgrade() { # $1 = tool, $2 = required minimum; $BREW_OUTDATED may list it
  local name="$1" min="$2" cur
  if ! command -v "$name" >/dev/null 2>&1; then
    echo "x $name: not installed - min $min -- brew install $name"
    UPGRADE_PENDING=1
    return 0
  fi
  cur="$(tool_version "$name")"
  if ! ver_ge "${cur:-0}" "$min"; then
    echo "x $name: ${cur:-?} - min $min - BELOW minimum -- brew upgrade $name"
    UPGRADE_PENDING=1
  elif [[ -n "$BREW_OUTDATED" ]] && grep -qxF "$name" <<<"$BREW_OUTDATED"; then
    echo "· $name: $cur - min $min ok - newer in brew (optional) -- brew upgrade $name"
    UPGRADE_OPTIONAL=1
  else
    echo "ok $name: $cur - min $min - up to date"
  fi
}

report_hooks_pin() { # $1 = repo root, $2 = config basename; REPIN=1 moves the pin
  local root="$1" cfg="$2" name cur latest
  name="$(basename "$root")"
  hooks_pin_state "$root/$cfg"
  cur="$PIN_CUR"; latest="$HOOKS_LATEST"
  case "$PIN_STATE" in
    none) return 0 ;;
    untagged) echo "ok $name: hooks pinned to $cur; no hooks-v* tag published yet" ;;
    latest) echo "ok $name: hooks pinned to $latest (latest)" ;;
    off-list)
      # never repin downward on a tag list that does not know the current pin
      echo "! $name: hooks pinned to $cur, which the tag list does not have (latest there: $latest) -- check the tag, or pull the skills clone if offline"
      UPGRADE_PENDING=1 ;;
    *)
      if [[ "${REPIN_HELD:-0}" == 1 ]]; then
        echo "! $name: hooks pinned to $cur, latest is $latest -- held until the override above is renamed"
        UPGRADE_PENDING=1
      elif [[ "$REPIN" == 1 && "$REPIN_DRY" == 1 ]]; then
        # still pending: the pin stays behind, so the run ends with exit 1
        if [[ "$cur" == "(default)" ]]; then
          echo "x $name: no ref: line under our remotes item in $cfg -- a repin cannot move it; set ref: $latest by hand"
        else
          echo "-- $name: dry run: would set ref: $cur -> $latest in $cfg; nothing changed"
        fi
        UPGRADE_PENDING=1
      elif [[ "$REPIN" != 1 ]]; then
        echo "! $name: hooks pinned to $cur, latest is $latest -- run: flowkit upgrade --repin"
        echo "   a workspace or folder of repos: flowkit upgrade --repin --all <dir> plans them all, --apply moves them"
        UPGRADE_PENDING=1
      elif set_pinned_ref "$root/$cfg" "$latest"; then
        echo "ok $name: hooks repinned $cur -> $latest in $cfg (commit it if the file is tracked)"
      else
        echo "x $name: no ref: line under our remotes item in $cfg -- set ref: $latest by hand"
        UPGRADE_PENDING=1
      fi ;;
  esac
}

refresh_local_pin() { # $1 = root, $2 = its absolute git dir; pins .git/hooks when a global
  # hooksPath would catch lefthook, or when the local pin names a folder the repo moved out of
  if hookspath_moved "$1" >/dev/null; then
    git -C "$1" config core.hooksPath "$(own_hooks_dir "$1")"
  elif hookspath_pin_stale "$1"; then
    git -C "$1" config core.hooksPath "$2/hooks"
  fi
}

prune_remote_caches() { # $1 = repo root; drops our hooks-v* caches no config pins
  local dir base keep=" " f d tag n=0 pin
  # the cache lives in the common git dir, shared by every worktree: their pins are unknown here
  [[ "$(git -C "$1" worktree list --porcelain 2>/dev/null | grep -c '^worktree ')" -le 1 ]] || return 0
  dir="$(git -C "$1" rev-parse --path-format=absolute --git-path info/lefthook-remotes 2>/dev/null)" || return 0
  [[ -d "$dir" ]] || return 0
  base="$(basename "${REMOTE_URL%/}" .git)"; [[ -n "$base" && "$base" != / ]] || return 0
  for f in lefthook.yml lefthook.yaml .lefthook.yml .lefthook.yaml lefthook-local.yml lefthook-local.yaml .lefthook-local.yml .lefthook-local.yaml; do
    [[ -f "$1/$f" ]] || continue
    # every hooks-v tag named anywhere in the file (any YAML shape, even comments): keeping too
    # much is cheap, losing a live cache is not; a named tag without its cache stops the prune
    while IFS= read -r pin; do
      # an offline install can exit 0 without the new cache: never leave the repo with none
      [[ -d "$dir/$base-$pin" || -d "$dir/$base-${pin/hooks-v/hooks--v}" ]] || return 0
      keep="$keep$pin "
    done < <(grep -oE 'hooks-v[0-9][0-9A-Za-z.+-]*' "$1/$f" | sort -u)
  done
  [[ "$keep" != " " ]] || return 0
  for d in "$dir/$base"-hooks-v* "$dir/$base"-hooks--v*; do
    [[ -d "$d" ]] || continue
    tag="${d##*/}"; tag="${tag#"$base"-}"; tag="${tag/hooks--v/hooks-v}"  # lefthook 2.x doubles the dash
    [[ "$keep" == *" $tag "* ]] && continue
    rm -rf "$d" && n=$((n + 1))
  done
  if [[ "$n" -gt 0 ]]; then echo "ok $(basename "$1"): removed $n old remotes cache(s)"; fi
}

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
  elif refresh_local_pin "$root" "$gitdir" \
       && ( cd "$root" && lefthook install --force >/dev/null 2>&1 ); then
    echo "ok $name: remotes refreshed (lefthook install re-synced this repo's cache)"
  else
    echo "x $name: lefthook install failed -- remotes NOT refreshed"
    return 1
  fi
}

run_upgrade() {
  BREW_OUTDATED=""
  if command -v brew >/dev/null 2>&1; then
    BREW_OUTDATED="$(brew outdated --quiet 2>/dev/null || true)"
  fi
  report_tool_upgrade lefthook "$MIN_LEFTHOOK"
  report_tool_upgrade gitleaks "$MIN_GITLEAKS"

  # this skills clone vs its public remote -- report only, never pull. It runs
  # first: the fetch also brings the hooks-v* tags the pin report compares to
  # FLOWKIT_SKILLS_CLONE: the suite points this at a throwaway clone so it never fetches into yours
  local clone="${FLOWKIT_SKILLS_CLONE:-$REPO_DIR}"
  if git -C "$clone" fetch --quiet --tags origin 2>/dev/null; then
    if ! skills_clone_state "$clone"; then
      echo "! skills repo: could not compare HEAD with origin/main -- run: git pull && make install"
      UPGRADE_PENDING=1
    elif [[ "$SK_BEHIND" == "0" ]]; then
      echo "ok skills repo: up to date with origin/main"
    else
      echo "! skills repo: $(skills_behind_msg) -- run: git pull && make install"
      UPGRADE_PENDING=1
    fi
  else
    echo "x skills repo: could not fetch origin -- check network/remote"
    UPGRADE_PENDING=1
  fi

  # standing inside a WIRED repo: report the hooks pin, then refresh the remotes
  # cache so a repin (or a just-merged change on a main pin) lands now, not in 24h
  local cwd_root="" cwd_cfgs="" f
  cwd_root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
  if [[ -n "$cwd_root" && "$cwd_root" != "$REPO_DIR" ]] \
     && command -v lefthook >/dev/null 2>&1 \
     && cwd_cfgs="$(lefthook_cfg_files "$cwd_root")"; then
    old_job="$(old_job_files "$cwd_root")"
    REPIN_HELD=0
    if [[ -n "$old_job" ]]; then
      echo "x $(basename "$cwd_root"): $old_job override the job 'ship-config-gate', now 'preship-config-gate' -- rename it there; a repin first would leave a broken job that blocks every push"
      UPGRADE_PENDING=1; REPIN_HELD=1
    fi
    # lefthook-local.yml overrides lefthook.yml: a pin moved in only one keeps reading the other
    for f in $cwd_cfgs; do report_hooks_pin "$cwd_root" "$f"; done
    REPIN_HELD=0
    if grep -qE '^## ship config[[:space:]]*$' "$cwd_root/CLAUDE.md" "$cwd_root/AGENTS.md" 2>/dev/null; then
      echo "! $(basename "$cwd_root"): '## ship config' is the old heading; rename it to '## preship config' (both still work)"
    fi
    # comments and docs that name the block go stale with the rename; history files keep it
    old_refs="$(git -c core.quotePath=false -C "$cwd_root" grep -l -F --no-color '## ship config' -- . \
      ':(exclude,glob)**/CLAUDE.md' ':(exclude,glob)**/AGENTS.md' ':(exclude,glob)**/CHANGELOG.md' \
      ':(exclude,glob)**/docs/JOURNAL/**' ':(exclude,glob)**/docs/TASK_COMPLETED/**' 2>/dev/null || true)"
    if [[ -n "$old_refs" ]]; then
      # awk reads all input: a head in a pipe can SIGPIPE the writer under pipefail
      shown="$(awk 'NR<=5 { printf "%s%s", (NR > 1 ? ", " : ""), $0 } END { if (NR > 5) printf " (+%d more)", NR - 5 }' <<<"$old_refs")"
      echo "! $(basename "$cwd_root"): '## ship config' also named in: $shown"
    fi

    if [[ "$REPIN_DRY" == 1 ]]; then echo "-- remotes cache not refreshed (dry run)"
    elif refresh_remotes_cache "$cwd_root"; then prune_remote_caches "$cwd_root"
    else UPGRADE_PENDING=1; fi
  elif [[ "$REPIN" == 1 ]]; then
    echo "x --repin: not inside a repo wired to $REMOTE_URL -- run it from the repo whose pin should move,"
    echo "   or flowkit upgrade --repin --all <dir> for every wired repo under a folder"
    UPGRADE_PENDING=1
  else
    # the pin check is per repo: say so, so a run from a workspace root is not read as "all current"
    echo "-- hooks pin: not checked (not inside a wired repo); every repo under a folder: flowkit upgrade --repin --all <dir>"
  fi

  if [[ "$UPGRADE_PENDING" -gt 0 ]]; then
    echo "-- updates pending"
    exit 1
  fi
  if [[ "$UPGRADE_OPTIONAL" -gt 0 ]]; then echo "-- nothing pending (· lines above are optional)"
  else echo "-- everything up to date"; fi
  exit 0
}
