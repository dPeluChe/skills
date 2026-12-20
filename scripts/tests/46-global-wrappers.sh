# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/INSTALL/FLOWKIT/GG/WRAPPER come from 00-helpers.sh via the runner
# ── global chain wrappers (#351): detect a lefthook stub in their place, restore
# them, git-guard asks before lefthook install, the pre-push gate drops GIT_DIR ──

GW="$TMP/gwrap"
mkdir -p "$GW/home" "$GW/hooks"
GW_CFG="$GW/gitconfig"
git config --file "$GW_CFG" core.hooksPath "$GW/hooks"
gw_env() { # $@ = command; isolated HOME and global git config
  env -u CLAUDE_PROJECT_DIR HOME="$GW/home" XDG_CACHE_HOME="$GW/cache" XDG_CONFIG_HOME="$GW/xdg" \
    GIT_CONFIG_GLOBAL="$GW_CFG" AGENTS_SKILLS_DIR="$GW/agents" CLAUDE_SKILLS_DIR="$GW/claude" \
    FLOWKIT_BIN_DIR="$GW/bin" FLOWKIT_NO_RC=1 CLAUDE_SETTINGS_FILE="$GW/settings.json" \
    AGENTS_HOOKS_DIR="$GW/hooks-harness" "$@"
}
# field state: pre-push and commit-msg wrappers fine, pre-commit replaced by a lefthook stub
chain_wrappers "$GW/hooks"
printf '#!/bin/sh\ncall_lefthook()\n{\n  lefthook "$@"\n}\ncall_lefthook run "pre-commit" "$@"\n' > "$GW/hooks/pre-commit"
chmod +x "$GW/hooks/pre-commit"
cp "$GW/hooks/pre-commit" "$GW/stub-before"

gw_env bash "$INSTALL" --check > "$TMP/gw-check.log" 2>&1 < /dev/null
if grep -q "x global core.hooksPath: chain wrapper(s) replaced or missing for: pre-commit -- .*flowkit hooks --restore-wrappers" "$TMP/gw-check.log"; then
  ok "global wrappers: flowkit check names the replaced pre-commit wrapper and the restore command"
else
  nope "global wrappers: flowkit check missed the lefthook stub (see $TMP/gw-check.log)"
fi

make_repo "$GW/nt-clone"
( cd "$GW/nt-clone" && gw_env env FLOWKIT_SKILLS_CLONE="$GW/nt-clone" bash "$FLOWKIT" notice ) \
  > "$TMP/gw-notice.log" 2>&1 < /dev/null
if grep -q "flowkit: global core.hooksPath: chain wrapper(s) replaced or missing for: pre-commit -- .*flowkit hooks --restore-wrappers" "$TMP/gw-notice.log"; then
  ok "global wrappers: the SessionStart notice says the wrapper was replaced"
else
  nope "global wrappers: notice silent on a replaced wrapper (see $TMP/gw-notice.log)"
fi

( cd "$GW" && gw_env bash "$FLOWKIT" hooks --restore-wrappers ) > "$TMP/gw-restore.log" 2>&1 < /dev/null
gw_rc=$?
gw_bak=""
for f in "$GW/hooks"/pre-commit.replaced-*.bak; do [[ -f "$f" ]] && gw_bak="$f"; done
if [[ "$gw_rc" -eq 0 ]] && grep -q "ok chain wrappers restored" "$TMP/gw-restore.log" \
   && grep -q 'git rev-parse --git-dir' "$GW/hooks/pre-commit" && [[ -x "$GW/hooks/pre-commit" ]] \
   && [[ -n "$gw_bak" ]] && cmp -s "$gw_bak" "$GW/stub-before"; then
  ok "global wrappers: --restore-wrappers puts the wrapper back and keeps the stub as .bak"
else
  nope "global wrappers: restore failed (rc=$gw_rc, see $TMP/gw-restore.log)"
fi

# the restored wrapper must really chain: a repo's own pre-commit stub runs through it
make_repo "$GW/chained"
printf '#!/bin/sh\necho CHAINED-RAN\nexit 1\n' > "$GW/chained/.git/hooks/pre-commit"
chmod +x "$GW/chained/.git/hooks/pre-commit"
echo x > "$GW/chained/f.txt"; git -C "$GW/chained" add f.txt
( cd "$GW/chained" && GIT_CONFIG_GLOBAL="$GW_CFG" git -c user.email=t@t.t -c user.name=t commit -q -m t ) \
  > "$TMP/gw-chain.log" 2>&1
gw_rc=$?
if [[ "$gw_rc" -ne 0 ]] && grep -q CHAINED-RAN "$TMP/gw-chain.log"; then
  ok "global wrappers: the restored wrapper delegates to the repo's .git/hooks"
else
  nope "global wrappers: restored wrapper did not run the repo hook (rc=$gw_rc, see $TMP/gw-chain.log)"
fi
# field case (2026-12): repos with a lefthook config and no stub of their own must keep running it
gw_commit() { # $1 = repo, $2 = message file or "" ; commit through the isolated global config
  local a=(-m t); [[ -z "${2:-}" ]] || a=(-F "$2")
  ( cd "$1" && GIT_CONFIG_GLOBAL="$GW_CFG" git -c user.email=t@t.t -c user.name=t commit -q "${a[@]}" )
}
make_repo "$GW/lh-only"
printf 'pre-commit:\n  jobs:\n    - name: probe\n      run: touch lh-pc-ran\n' > "$GW/lh-only/lefthook.yml"
echo x > "$GW/lh-only/f.txt"; git -C "$GW/lh-only" add f.txt
gw_commit "$GW/lh-only" "" > "$TMP/gw-lh.log" 2>&1; gw_rc=$?
if [[ "$gw_rc" -eq 0 && -f "$GW/lh-only/lh-pc-ran" ]]; then
  ok "global wrappers: a repo with a lefthook config and no hook of its own still runs lefthook"
else
  nope "global wrappers: lefthook did not run through the wrapper (rc=$gw_rc, see $TMP/gw-lh.log)"
fi

make_repo "$GW/own-and-lh"
printf 'pre-commit:\n  jobs:\n    - name: probe\n      run: touch lh-pc-ran\n' > "$GW/own-and-lh/lefthook.yml"
printf '#!/bin/sh\necho OWN-RAN\n' > "$GW/own-and-lh/.git/hooks/pre-commit"; chmod +x "$GW/own-and-lh/.git/hooks/pre-commit"
echo x > "$GW/own-and-lh/f.txt"; git -C "$GW/own-and-lh" add f.txt
gw_commit "$GW/own-and-lh" "" > "$TMP/gw-own.log" 2>&1
if grep -q OWN-RAN "$TMP/gw-own.log" && [[ ! -f "$GW/own-and-lh/lh-pc-ran" ]]; then
  ok "global wrappers: the repo's own hook wins, lefthook does not run twice"
else
  nope "global wrappers: own hook and lefthook both ran or neither (see $TMP/gw-own.log)"
fi

git -C "$GW/own-and-lh" -c user.email=t@t.t -c user.name=t commit -qm base --no-verify >/dev/null 2>&1
git -C "$GW/own-and-lh" worktree add -q "$GW/own-wt" -b wt-branch >/dev/null 2>&1
echo y > "$GW/own-wt/f2.txt"; git -C "$GW/own-wt" add f2.txt
gw_commit "$GW/own-wt" "" > "$TMP/gw-wt.log" 2>&1
if grep -q OWN-RAN "$TMP/gw-wt.log"; then
  ok "global wrappers: a worktree runs the hook kept in the common .git/hooks"
else
  nope "global wrappers: worktree did not reach the common hook (see $TMP/gw-wt.log)"
fi

make_repo "$GW/bare-bones"
echo x > "$GW/bare-bones/f.txt"; git -C "$GW/bare-bones" add f.txt
gw_commit "$GW/bare-bones" "" > "$TMP/gw-none.log" 2>&1; gw_rc=$?
if [[ "$gw_rc" -eq 0 ]] && ! grep -qi "config files\|lefthook" "$TMP/gw-none.log"; then
  ok "global wrappers: a repo with no hook and no config commits in silence"
else
  nope "global wrappers: noise or failure in a repo with nothing wired (rc=$gw_rc, see $TMP/gw-none.log)"
fi

printf 'feat: x\n\nBody stays.\n\nCo-Authored-By: Codex <noreply@openai.com>\nCo-authored-by: Devin AI <devin-ai-integration[bot]@users.noreply.github.com>\nCo-authored-by: agy <agy@google.com>\nCo-authored-by: Gemini <gemini@google.com>\nCo-authored-by: Kwame Agyei <kwame@example.com>\nGenerated with Codex CLI\n' > "$TMP/gw-msg.txt"
echo y >> "$GW/bare-bones/f.txt"; git -C "$GW/bare-bones" add f.txt
gw_commit "$GW/bare-bones" "$TMP/gw-msg.txt" > "$TMP/gw-msg.log" 2>&1
gw_body="$(git -C "$GW/bare-bones" log -1 --format=%B)"
if [[ "$gw_body" == *"Body stays."* && "$gw_body" == *"Kwame Agyei"* ]] \
   && ! grep -qiE 'codex|devin|agy@|gemini|generated with' <<< "$gw_body"; then
  ok "global wrappers: commit-msg strips Codex, Devin, Agy and Gemini trailers, keeps a human named Agyei"
else
  nope "global wrappers: commit-msg strip wrong (body: $gw_body)"
fi
if grep -q 'run pre-push' "$GW/hooks/pre-push" && grep -q 'run pre-commit' "$GW/hooks/pre-commit" \
   && ! grep -q 'co-authored-by' "$GW/hooks/pre-push"; then
  ok "global wrappers: each wrapper runs its own lefthook hook, only commit-msg strips"
else
  nope "global wrappers: wrapper bodies wrong"
fi

gw_env bash "$INSTALL" --check > "$TMP/gw-check.log" 2>&1 < /dev/null
( cd "$GW" && gw_env bash "$FLOWKIT" hooks --restore-wrappers ) > "$TMP/gw-restore2.log" 2>&1 < /dev/null
chmod -x "$GW/hooks/pre-push"
( cd "$GW" && gw_env bash "$FLOWKIT" hooks --restore-wrappers ) > "$TMP/gw-restore3.log" 2>&1 < /dev/null
gw_rc=$?
if [[ "$gw_rc" -eq 0 ]] && grep -q "restored chain wrapper: .*/pre-push" "$TMP/gw-restore3.log" && [[ -x "$GW/hooks/pre-push" ]]; then
  ok "global wrappers: a non-executable wrapper (git skips it) counts as broken and is restored"
else
  nope "global wrappers: non-executable wrapper not caught (rc=$gw_rc, see $TMP/gw-restore3.log)"
fi
# a wrapper written by an older flowkit is rewritten; one without the flowkit marker is left alone
printf '#!/bin/sh\n# Chain wrapper (flowkit): old\ngit rev-parse --git-dir >/dev/null\n' > "$GW/hooks/pre-push"
printf '#!/bin/sh\n# mine\ngit rev-parse --git-dir >/dev/null\n' > "$GW/hooks/pre-commit"
cp "$GW/hooks/pre-commit" "$GW/custom-before"
gw_env bash "$INSTALL" --check > "$TMP/gw-stale-check.log" 2>&1 < /dev/null
( cd "$GW" && gw_env bash "$FLOWKIT" hooks --restore-wrappers ) > "$TMP/gw-stale.log" 2>&1 < /dev/null
if grep -q "chain wrapper(s) from an older flowkit: pre-push -- " "$TMP/gw-stale-check.log" \
   && grep -q "restored chain wrapper: .*/pre-push" "$TMP/gw-stale.log" && grep -q '@HOOK@\|lefthook run pre-push' "$GW/hooks/pre-push" \
   && cmp -s "$GW/hooks/pre-commit" "$GW/custom-before"; then
  ok "global wrappers: an older flowkit wrapper is reported and rewritten, a custom one is left alone"
else
  nope "global wrappers: stale wrapper not handled (see $TMP/gw-stale.log)"
fi
: > "$GW/gitconfig-none"
( cd "$GW" && env HOME="$GW/home" GIT_CONFIG_GLOBAL="$GW/gitconfig-none" bash "$FLOWKIT" hooks --restore-wrappers ) \
  > "$TMP/gw-restore4.log" 2>&1 < /dev/null
gw_rc=$?
if [[ "$gw_rc" -eq 0 ]] && grep -q "ok no global core.hooksPath: nothing to restore" "$TMP/gw-restore4.log"; then
  ok "global wrappers: --restore-wrappers with no global hooksPath says so and exits 0"
else
  nope "global wrappers: restore with no global hooksPath failed (rc=$gw_rc, see $TMP/gw-restore4.log)"
fi
if grep -q "ok global chain wrappers" "$TMP/gw-check.log" && ! grep -q "replaced or missing" "$TMP/gw-check.log" \
   && grep -q "ok chain wrappers intact" "$TMP/gw-restore2.log"; then
  ok "global wrappers: healthy wrappers pass check, a second restore changes nothing"
else
  nope "global wrappers: false alarm after restore (see $TMP/gw-check.log / gw-restore2.log)"
fi

# git-guard: lefthook install with a global hooksPath and no local pin asks the human
make_repo "$GW/unpinned"
make_repo "$GW/pinned"
git -C "$GW/pinned" config core.hooksPath "$GW/pinned/.git/hooks"
gw_gg() { GIT_CONFIG_GLOBAL="$3" run_gg "$1" "$2"; } # $1 = command, $2 = cwd, $3 = global gitconfig
if gw_gg "lefthook install" "$GW/unpinned" "$GW_CFG" \
   && grep -q '"permissionDecision": "ask"' "$TMP/out.log" && grep -q "flowkit hooks" "$TMP/out.log" \
   && gw_gg "cd app && npx lefthook install --force" "$GW/unpinned" "$GW_CFG" \
   && grep -q '"permissionDecision": "ask"' "$TMP/out.log"; then
  ok "git-guard: lefthook install under a global hooksPath with no local pin asks first"
else
  nope "git-guard: lefthook install did not ask (see $TMP/out.log)"
fi
gw_gg_hard=1
for cmd in "lefthook install && git push --force" "lefthook install && git commit --no-verify -m x"; do
  if gw_gg "$cmd" "$GW/unpinned" "$GW_CFG"; [[ $? -ne 2 ]] || grep -q permissionDecision "$TMP/out.log"; then
    gw_gg_hard=0; nope "git-guard: a block lost to the lefthook ask: $cmd"
  fi
done
[[ "$gw_gg_hard" -eq 1 ]] && ok "git-guard: a destructive or bypass command after lefthook install still blocks (exit 2)"
gw_gg_quiet=1
for c in "$GW/pinned|$GW_CFG|lefthook install" "$GW/unpinned|$GW/gitconfig-none|lefthook install" \
         "$GW/unpinned|$GW_CFG|lefthook run pre-commit" "$GW/unpinned|$GW_CFG|echo lefthook installed"; do
  IFS='|' read -r d g cmd <<<"$c"
  if ! gw_gg "$cmd" "$d" "$g" || [[ -s "$TMP/out.log" || -s "$TMP/err.log" ]]; then
    gw_gg_quiet=0; nope "git-guard: should pass silently: '$cmd' in $(basename "$d")"
  fi
done
[[ "$gw_gg_quiet" -eq 1 ]] && ok "git-guard: pinned repo, no global hooksPath, lefthook run and prose pass silently"

# pre-push gate: a GIT_DIR inherited from the hook must not reach the repo's own commands
make_fixture "$GW/gate" <<'EOF'
## preship config

```yaml
lint: t="$(mktemp -d)" && cd "$t" && git init -q && [ "$(git rev-parse --absolute-git-dir)" = "$(pwd -P)/.git" ]
```
EOF
( cd "$GW/gate" && GIT_DIR="$GW/gate/.git" sh "$WRAPPER" src/app.ts ) > "$TMP/gw-gate.log" 2>&1
gw_rc=$?
if [[ "$gw_rc" -eq 0 ]] && grep -q "pre-push ok: lint in" "$TMP/gw-gate.log"; then
  ok "pre-push gate: the hook's GIT_DIR is dropped, so the lint's temp repo is its own"
else
  nope "pre-push gate: inherited GIT_DIR reached the gate command (rc=$gw_rc, see $TMP/gw-gate.log)"
fi
