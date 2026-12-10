# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/REPO_DIR come from 00-helpers.sh via the runner
# ── Claude Code harness hooks: git-guard, secret-guard, settings merge ──────

SG="$REPO_DIR/hooks/harness/secret-guard.sh"

if [[ -x "$GG" ]]; then
  ok "git-guard present and executable"

  GG_BLOCK=(
    "git push --force origin main"
    "git push -f"
    "git reset --hard HEAD~3"
    "git clean -fd"
    "git branch -D feature-x"
    "git stash drop"
    "git checkout -- ."
    "git update-ref -d refs/heads/x"
    "git filter-branch --tree-filter true HEAD"
    "git commit --no-verify -m wip"
    "git commit -n -m wip"
    "git commit -anm wip"
    $'bash <<EOF\ngit commit --no-verify -m x\nEOF'
    $'cat <<EOF\nx\nEOF\ngit commit -n -m wip'
    "LEFTHOOK=0 git commit -m wip"
    "git push origin +main"
    "git push origin +HEAD:main"
    "git push origin :old-branch"
    "git push origin --delete old-branch"
    "git push -d origin old-branch"
    "git -c core.hooksPath=/dev/null commit -m wip"
    "git -c core.hooksPath=/dev/null push"
    "git -C repo -c core.hookspath=x push"
    "git config core.hooksPath /dev/null"
    "git config --local core.hooksPath=.nohooks"
    "git config --unset core.hooksPath"
    "git checkout -f main"
    "git checkout --force"
    "git restore ."
    "git restore --staged --worktree -- ."
    "git switch --discard-changes main"
    "git switch -f main"
    "git worktree remove --force ../wt"
    "git branch --delete --force feature-x"
    "git branch -d -f feature-x"
    "git branch -Df feature-x"
    "git -c \"core.hooksPath=/dev/null\" commit -m wip"
    "git config core.hooksPath \"/dev/null\""
    "git config core.hooksPath ''"
    "git config --unset \"core.hooksPath\""
    "git config unset core.hooksPath"
    "GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null git commit -m wip"
    "git push origin \"+main\""
    "git push origin ':old-branch'"
    "git push -ud origin old-branch"
    "git branch --force --delete feature-x"
    "git branch -df feature-x"
  )
  gg_bad=0
  for cmd in "${GG_BLOCK[@]}"; do
    run_gg "$cmd"; rc=$?
    if [[ "$rc" -ne 2 || ! -s "$TMP/err.log" ]]; then
      nope "git-guard: NOT blocked (rc=$rc): $cmd"
      gg_bad=1
    fi
  done
  [[ "$gg_bad" -eq 0 ]] && ok "git-guard: ${#GG_BLOCK[@]} destructive/bypass commands block with exit 2 + stderr"

  GG_PASS=(
    "git push --force-with-lease origin main"
    "git push origin main"
    "git push -n origin main"
    "git commit -m \"fix the -n flag\""
    "git commit --no-edit"
    "git commit -m \"mention --no-verify in prose\""
    $'cat > m.txt <<\'EOF\'\ngit commit -n is the short form\nEOF\ngit commit -F m.txt'
    $'cat <<-EOF\n\tgit push --force\n\tEOF\ngit status'
    "git status"
    "git checkout -- src/app.ts"
    "git checkout -b feature-x"
    "git checkout feature-x"
    "git branch -d feature-x"
    "git branch --delete feature-x"
    "git restore src/app.ts"
    "git switch main"
    "git worktree remove ../wt"
    "git push origin HEAD:main"
    "git push -u origin feature-x"
    "git config core.hooksPath"
    "git config --get core.hooksPath"
    "git -c user.name=x commit -m wip"
    "git push -o title=\"a +b\" origin main"
    "git branch -d a && git branch -f b main"
    "gh pr create --body \"never run git -c core.hooksPath=/dev/null commit\""
    "git config get core.hooksPath"
    "gh pr create --body 'run git checkout -f now'"
    "ls -la"
    "npm run build --force"
  )
  gg_bad=0
  for cmd in "${GG_PASS[@]}"; do
    if ! run_gg "$cmd" || [[ -s "$TMP/err.log" ]]; then
      nope "git-guard: safe command did not pass silently: $cmd"
      gg_bad=1
    fi
  done
  [[ "$gg_bad" -eq 0 ]] && ok "git-guard: ${#GG_PASS[@]} safe/non-git commands pass silently (exit 0)"

  if bash_hook_json "git push --force origin main" \
       | FLOWKIT_GIT_GUARD=off bash "$GG" > "$TMP/out.log" 2> "$TMP/err.log" \
     && grep -q "FLOWKIT_GIT_GUARD=off" "$TMP/err.log"; then
    ok "git-guard: FLOWKIT_GIT_GUARD=off escape hatch passes with a warning"
  else
    nope "git-guard: escape hatch should exit 0 and warn on stderr"
  fi
else
  nope "hooks/harness/git-guard.sh missing or not executable"
fi

write_hook_json() { # $1 = file_path, $2 = content → PreToolUse(Write) JSON
  python3 -c 'import json,sys;print(json.dumps({"tool_name":"Write","tool_input":{"file_path":sys.argv[1],"content":sys.argv[2]}}))' "$1" "$2"
}
edit_hook_json() { # $1 = file_path, $2 = new_string → PreToolUse(Edit) JSON
  python3 -c 'import json,sys;print(json.dumps({"tool_name":"Edit","tool_input":{"file_path":sys.argv[1],"new_string":sys.argv[2]}}))' "$1" "$2"
}
multiedit_hook_json() { # $1 = file_path, $2 = new_string of the 2nd edit
  python3 -c 'import json,sys;print(json.dumps({"tool_name":"MultiEdit","tool_input":{"file_path":sys.argv[1],"edits":[{"old_string":"a","new_string":"b"},{"old_string":"c","new_string":sys.argv[2]}]}}))' "$1" "$2"
}
notebook_hook_json() { # $1 = notebook_path, $2 = new_source
  python3 -c 'import json,sys;print(json.dumps({"tool_name":"NotebookEdit","tool_input":{"notebook_path":sys.argv[1],"new_source":sys.argv[2]}}))' "$1" "$2"
}
run_sg() { bash "$SG" > "$TMP/out.log" 2> "$TMP/err.log"; }

if [[ -x "$SG" ]]; then
  ok "secret-guard present and executable"
  # secret-shaped fixtures assembled at runtime so this source file itself
  # never carries a literal the guards (or gitleaks) would flag
  FAKE_DPAT="dpat_$(printf 'a%.0s' {1..64})"
  FAKE_AKIA="AKIA$(printf 'ABCDEFGHIJKLMNOP')"

  write_hook_json "config.js" "const token = \"$FAKE_DPAT\";" | run_sg; rc=$?
  if [[ "$rc" -eq 2 ]] && grep -q "secret detected (rule" "$TMP/err.log"; then
    ok "secret-guard: real-shaped dpat_ in content blocks with rule named"
  else
    nope "secret-guard: dpat content should block with exit 2 (rc=$rc)"
  fi

  edit_hook_json "deploy.py" "key = '$FAKE_AKIA'" | run_sg; rc=$?
  if [[ "$rc" -eq 2 ]] && grep -q "secret detected (rule" "$TMP/err.log"; then
    ok "secret-guard: AKIA key in new_string (Edit) blocks"
  else
    nope "secret-guard: AKIA new_string should block with exit 2 (rc=$rc)"
  fi

  if write_hook_json "README.md" "Use your token: dpat_<your-token-here>" | run_sg; then
    ok "secret-guard: documented placeholder passes the allowlist"
  else
    nope "secret-guard: placeholder dpat_<...> was flagged (allowlist broken)"
  fi

  if write_hook_json "src/app.ts" "export const answer = 42;" | run_sg; then
    ok "secret-guard: clean content passes"
  else
    nope "secret-guard: clean content should pass"
  fi

  multiedit_hook_json "config.js" "key = \"$FAKE_AKIA\"" | run_sg; rc=$?
  rc2=0; notebook_hook_json "nb.ipynb" "key = '$FAKE_AKIA'" | run_sg || rc2=$?
  if [[ "$rc" -eq 2 && "$rc2" -eq 2 ]]; then
    ok "secret-guard: a key in a MultiEdit edit or a NotebookEdit cell blocks"
  else
    nope "secret-guard: MultiEdit/NotebookEdit should block (rc=$rc, $rc2)"
  fi

  rc=0; write_hook_json "web/package-lock.json" "\"k\": \"$FAKE_AKIA\"" | run_sg || rc=$?
  rc2=0; write_hook_json "app/pnpm-lock.yaml" "k: $FAKE_AKIA" | run_sg || rc2=$?
  rc3=0; write_hook_json "lockfile.ts" "key = '$FAKE_AKIA'" | run_sg || rc3=$?
  if [[ "$rc" -eq 0 && "$rc2" -eq 0 && "$rc3" -eq 2 ]]; then
    ok "secret-guard: allowlisted lockfiles skip the scan; a source file named like one does not"
  else
    nope "secret-guard: lockfile/binary skip wrong (npm=$rc pnpm=$rc2 ts=$rc3)"
  fi

  write_hook_json ".env" "FOO=bar" | run_sg; rc=$?
  if [[ "$rc" -eq 2 ]] && grep -q "\.env" "$TMP/err.log"; then
    ok "secret-guard: .env file_path blocks outright"
  else
    nope "secret-guard: .env path should block (rc=$rc)"
  fi

  write_hook_json "apps/web/.env.local" "FOO=bar" | run_sg; rc=$?
  if [[ "$rc" -eq 2 ]]; then
    ok "secret-guard: nested .env.local blocks too"
  else
    nope "secret-guard: nested .env.local should block (rc=$rc)"
  fi

  if write_hook_json ".env.example" "API_KEY=your-key-here" | run_sg; then
    ok "secret-guard: .env.example with placeholders passes"
  else
    nope "secret-guard: .env.example should pass"
  fi
  if write_hook_json "config/.env.ejemplo" "API_KEY=tu-llave" | run_sg; then
    ok "secret-guard: .env.ejemplo template passes, same list as the pre-commit hook"
  else
    nope "secret-guard: .env.ejemplo should pass like the pre-commit hook allows"
  fi

  # fallback net: run with a PATH that has python3 but no gitleaks/jq
  run_sg_fb() { env PATH=/usr/bin:/bin /bin/bash "$SG" > "$TMP/out.log" 2> "$TMP/err.log"; }
  if env PATH=/usr/bin:/bin /usr/bin/python3 -c '' 2>/dev/null; then
    write_hook_json "config.js" "const token = \"$FAKE_DPAT\";" | run_sg_fb; rc=$?
    if [[ "$rc" -eq 2 ]] && grep -q "secret detected (rule" "$TMP/err.log"; then
      ok "secret-guard fallback (no gitleaks in PATH): dpat content still blocks"
    else
      nope "secret-guard fallback: dpat content should block (rc=$rc)"
    fi
    if write_hook_json "README.md" "Use your token: dpat_<your-token-here>" | run_sg_fb \
       && write_hook_json "src/app.ts" "export const answer = 42;" | run_sg_fb; then
      ok "secret-guard fallback: placeholder + clean content pass"
    else
      nope "secret-guard fallback: placeholder/clean content should pass"
    fi
  else
    echo "· /usr/bin/python3 unavailable -- secret-guard fallback fixtures skipped (non-fatal)"
  fi
else
  nope "hooks/harness/secret-guard.sh missing or not executable"
fi

# install.sh --harness: settings merge is idempotent and preserves the JSON
HARNESS_TMP="$TMP/harness"
mkdir -p "$HARNESS_TMP"
H_SETTINGS="$HARNESS_TMP/settings.json"
cat > "$H_SETTINGS" <<'EOF'
{
  "model": "opus",
  "hooks": {
    "PostToolUse": [
      { "matcher": "Bash", "hooks": [{ "type": "command", "command": "echo done" }] }
    ]
  }
}
EOF
run_harness_install() {
  AGENTS_HOOKS_DIR="$HARNESS_TMP/hooks-harness" CLAUDE_SETTINGS_FILE="$H_SETTINGS" \
    bash "$REPO_DIR/scripts/install.sh" --harness > "$TMP/out.log" 2> "$TMP/err.log"
}
if run_harness_install; then
# shellcheck disable=SC2016  # $HOME is a literal in the merged settings command
  merged_ok="$(python3 -c '
import json, sys
d = json.load(open(sys.argv[1]))
pre = d.get("hooks", {}).get("PreToolUse", [])
cmds = [h.get("command") for e in pre for h in e.get("hooks", [])]
matchers = [e.get("matcher") for e in pre]
ok = (
    d.get("model") == "opus"
    and "PostToolUse" in d.get("hooks", {})
    and "Bash" in matchers and "Edit|Write|MultiEdit|NotebookEdit" in matchers
    and "$HOME/.agents/hooks-harness/git-guard.sh" in cmds
    and "$HOME/.agents/hooks-harness/secret-guard.sh" in cmds
    and [e.get("matcher") for e in d["hooks"].get("SessionStart", [])] == ["startup|resume|clear"]
    and d["hooks"]["SessionStart"][0]["hooks"][0]["command"] == "$HOME/.agents/hooks-harness/session-notice.sh"
)
print("yes" if ok else "no")
' "$H_SETTINGS")"
  if [[ "$merged_ok" == "yes" ]] \
     && [[ "$(readlink "$HARNESS_TMP/hooks-harness")" == "$REPO_DIR/hooks/harness" ]] \
     && [[ -f "$H_SETTINGS.bak" ]]; then
    ok "--harness: symlink + both guards + SessionStart notice merged, existing settings preserved, .bak written"
  else
    nope "--harness: merge/link/backup incomplete (see $H_SETTINGS)"
  fi
  cp "$H_SETTINGS" "$TMP/harness-run1.json"
  if run_harness_install && cmp -s "$H_SETTINGS" "$TMP/harness-run1.json" \
     && grep -q "already there" "$TMP/out.log"; then
    ok "--harness: second run is a no-op (idempotent merge)"
  else
    nope "--harness: second run changed settings.json or did not report 'already there'"
  fi
  if AGENTS_HOOKS_DIR="$HARNESS_TMP/hooks-harness" CLAUDE_SETTINGS_FILE="$H_SETTINGS" \
       AGENTS_SKILLS_DIR="$TMP/h-agents" CLAUDE_SKILLS_DIR="$TMP/h-claude" \
       FLOWKIT_BIN_DIR="$TMP/h-bin" bash "$REPO_DIR/scripts/install.sh" --check \
       > "$TMP/out.log" 2>&1; grep -q "ok harness hooks (link + 3 settings entries)" "$TMP/out.log"; then
    ok "--check: validates harness link + settings entries once installed"
  else
    nope "--check: harness validation line missing (see $TMP/out.log)"
  fi
  # an install from before the notice: --check names the missing entry and the fix
  cp "$H_SETTINGS" "$TMP/harness-nonotice.json"
  python3 -c 'import json,sys;p=sys.argv[1];d=json.load(open(p));del d["hooks"]["SessionStart"];json.dump(d,open(p,"w"))' "$TMP/harness-nonotice.json"
  # exit code not asserted: the temp chain here is incomplete, as in the --check case above
  AGENTS_HOOKS_DIR="$HARNESS_TMP/hooks-harness" CLAUDE_SETTINGS_FILE="$TMP/harness-nonotice.json" \
    AGENTS_SKILLS_DIR="$TMP/h-agents" CLAUDE_SKILLS_DIR="$TMP/h-claude" \
    FLOWKIT_BIN_DIR="$TMP/h-bin" bash "$REPO_DIR/scripts/install.sh" --check > "$TMP/out.log" 2>&1
  if ! grep -q "^x harness" "$TMP/out.log" \
     && grep -q "^! harness settings entry missing: startup|resume|clear -> .*session-notice.sh -- run: flowkit harness" "$TMP/out.log" \
     && grep -q "ok harness guards (link + 2 settings entries)" "$TMP/out.log"; then
    ok "--check: a harness without the SessionStart notice warns (no x line) and names flowkit harness"
  else
    nope "--check: missing SessionStart entry should warn, not fail (see $TMP/out.log)"
  fi
  # an older notice entry on matcher startup is a migration (was startup): still a warning
  cp "$H_SETTINGS" "$TMP/harness-oldnotice.json"
  python3 -c 'import json,sys;p=sys.argv[1];d=json.load(open(p));d["hooks"]["SessionStart"][0]["matcher"]="startup";json.dump(d,open(p,"w"))' "$TMP/harness-oldnotice.json"
  AGENTS_HOOKS_DIR="$HARNESS_TMP/hooks-harness" CLAUDE_SETTINGS_FILE="$TMP/harness-oldnotice.json" \
    AGENTS_SKILLS_DIR="$TMP/h-agents" CLAUDE_SKILLS_DIR="$TMP/h-claude" \
    FLOWKIT_BIN_DIR="$TMP/h-bin" bash "$REPO_DIR/scripts/install.sh" --check > "$TMP/out.log" 2>&1
  if ! grep -q "^x harness" "$TMP/out.log" \
     && grep -q "^! harness settings entry missing: .*session-notice.sh (was startup) -- run: flowkit harness" "$TMP/out.log"; then
    ok "--check: a notice entry on the old startup matcher warns, not fails"
  else
    nope "--check: old startup notice entry should warn, not fail (see $TMP/out.log)"
  fi
  # a missing guard still fails
  python3 -c 'import json,sys;p=sys.argv[1];d=json.load(open(p));d["hooks"]["PreToolUse"]=[e for e in d["hooks"]["PreToolUse"] if e["matcher"]!="Bash"];json.dump(d,open(p,"w"))' "$TMP/harness-nonotice.json"
  if ! AGENTS_HOOKS_DIR="$HARNESS_TMP/hooks-harness" CLAUDE_SETTINGS_FILE="$TMP/harness-nonotice.json" \
       AGENTS_SKILLS_DIR="$TMP/h-agents" CLAUDE_SKILLS_DIR="$TMP/h-claude" \
       FLOWKIT_BIN_DIR="$TMP/h-bin" bash "$REPO_DIR/scripts/install.sh" --check > "$TMP/out.log" 2>&1 \
     && grep -q "^x harness settings entry missing: Bash -> .*git-guard.sh" "$TMP/out.log"; then
    ok "--check: a missing git-guard entry still fails"
  else
    nope "--check: missing git-guard entry should fail (see $TMP/out.log)"
  fi
else
  nope "--harness: install exited non-zero (see $TMP/err.log)"
fi

# an install from before MultiEdit/NotebookEdit coverage is widened in place, not duplicated
H_OLD="$HARNESS_TMP/settings-old.json"
cat > "$H_OLD" <<'JSON'
{ "hooks": { "PreToolUse": [
  { "matcher": "Bash", "hooks": [{ "type": "command", "command": "$HOME/.agents/hooks-harness/git-guard.sh" }] },
  { "matcher": "Edit|Write", "hooks": [{ "type": "command", "command": "$HOME/.agents/hooks-harness/secret-guard.sh" }] }
] } }
JSON
if AGENTS_HOOKS_DIR="$HARNESS_TMP/hooks-harness" CLAUDE_SETTINGS_FILE="$H_OLD" \
     bash "$REPO_DIR/scripts/install.sh" --harness > "$TMP/out.log" 2> "$TMP/err.log" \
   && [[ "$(python3 -c 'import json,sys;print(",".join(e["matcher"] for e in json.load(open(sys.argv[1]))["hooks"]["PreToolUse"]))' "$H_OLD")" \
         == "Bash,Edit|Write|MultiEdit|NotebookEdit" ]]; then
  ok "--harness: an old Edit|Write secret-guard entry is widened to MultiEdit|NotebookEdit, not duplicated"
else
  nope "--harness: legacy secret-guard matcher not migrated (see $H_OLD)"
fi

# a first notice install on matcher startup is widened to startup|resume|clear, not duplicated
H_SS="$HARNESS_TMP/settings-startup.json"
cat > "$H_SS" <<'JSON'
{ "hooks": { "SessionStart": [
  { "matcher": "startup", "hooks": [{ "type": "command", "command": "$HOME/.agents/hooks-harness/session-notice.sh" }] }
] } }
JSON
if AGENTS_HOOKS_DIR="$HARNESS_TMP/hooks-harness" CLAUDE_SETTINGS_FILE="$H_SS" \
     bash "$REPO_DIR/scripts/install.sh" --harness > "$TMP/out.log" 2> "$TMP/err.log" \
   && [[ "$(python3 -c 'import json,sys;print(",".join(e["matcher"] for e in json.load(open(sys.argv[1]))["hooks"]["SessionStart"]))' "$H_SS")" \
         == "startup|resume|clear" ]]; then
  ok "--harness: a SessionStart notice entry on startup is widened to startup|resume|clear, not duplicated"
else
  nope "--harness: SessionStart matcher not migrated (see $H_SS)"
fi
