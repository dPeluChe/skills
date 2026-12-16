# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/REPO_DIR/INSTALL come from 00-helpers.sh via the runner
# ── chain: sync mode links skills + FLOW + flowkit into an isolated home ────
# The 2-hop chain (~/.claude/skills -> ~/.agents/skills -> repo) is recreated
# under $TMP so hop2's relative target (../../.agents/skills/<name>) resolves.
# Exit codes are NOT asserted here: sync/check flag non-main branches by design.

CH="$TMP/chain-home"
mkdir -p "$CH/.agents/skills" "$CH/.claude/skills" "$CH/bin"

run_chain_install() { # $@ = install.sh args -- fully isolated env, no rc writes
  AGENTS_SKILLS_DIR="$CH/.agents/skills" CLAUDE_SKILLS_DIR="$CH/.claude/skills" \
    FLOWKIT_BIN_DIR="$CH/bin" FLOWKIT_NO_RC=1 \
    CLAUDE_SETTINGS_FILE="$CH/settings.json" AGENTS_HOOKS_DIR="$CH/hooks-harness" \
    bash "$INSTALL" "$@" > "$TMP/out.log" 2> "$TMP/err.log" < /dev/null
}

run_chain_install || true
chain_n=0; chain_bad=0
for d in "$REPO_DIR"/skills/*/; do
  chain_name="$(basename "$d")"
  chain_n=$((chain_n + 1))
  if [[ ! -f "$CH/.claude/skills/$chain_name/SKILL.md" ]]; then
    nope "chain: $chain_name does not resolve to SKILL.md through hop1+hop2"
    chain_bad=1
  fi
done
[[ "$chain_bad" -eq 0 ]] && ok "chain: all $chain_n skills resolve through hop1+hop2 to SKILL.md"

if [[ "$(readlink "$CH/.agents/skills/CODING_FLOW.md" 2>/dev/null)" == "$REPO_DIR/CODING_FLOW.md" ]] \
   && [[ "$(readlink "$CH/.agents/skills/FLOW_CLAUDE.md" 2>/dev/null)" == "$REPO_DIR/CODING_FLOW.md" ]]; then
  ok "chain: CODING_FLOW.md linked into the agents hub, old name FLOW_CLAUDE.md served for the transition"
else
  nope "chain: CODING_FLOW.md or its transition link FLOW_CLAUDE.md missing or wrong in $CH/.agents/skills"
fi

if [[ "$(readlink "$CH/bin/flowkit" 2>/dev/null)" == "$REPO_DIR/bin/flowkit" ]] \
   && "$CH/bin/flowkit" help >/dev/null 2>&1; then
  ok "chain: ~/bin-style flowkit link created and runnable through the link"
else
  nope "chain: flowkit link missing/wrong or not runnable ($CH/bin/flowkit)"
fi

if grep -q "add this line to" "$TMP/out.log"; then
  ok "chain: FLOWKIT_NO_RC=1 prints the PATH export line instead of editing the rc"
else
  nope "chain: expected the PATH export note under FLOWKIT_NO_RC=1 (see $TMP/out.log)"
fi

run_chain_install --check || true
chain_bad=0
for d in "$REPO_DIR"/skills/*/; do
  chain_name="$(basename "$d")"
  grep -qx "ok $chain_name" "$TMP/out.log" || { nope "chain check: no 'ok $chain_name' line"; chain_bad=1; }
done
[[ "$chain_bad" -eq 0 ]] && ok "chain check: doctor reports 'ok <skill>' for all $chain_n skills"

ln -s "$REPO_DIR/skills/definitely-gone" "$CH/.agents/skills/definitely-gone"
run_chain_install --prune || true
if [[ ! -L "$CH/.agents/skills/definitely-gone" ]] && grep -q "pruned orphan" "$TMP/out.log"; then
  ok "chain prune: dangling repo-pointing link removed and reported"
else
  nope "chain prune: orphan link survived or not reported (see $TMP/out.log)"
fi

# #168: where readlink has no -f (older macOS, BusyBox) prune must not take live links for orphans
mkdir -p "$TMP/no-f-bin"
cat > "$TMP/no-f-bin/readlink" <<'SH'
#!/bin/sh
case "$1" in -f) echo "readlink: illegal option -- f" >&2; exit 1 ;; esac
exec /usr/bin/readlink "$@"
SH
chmod +x "$TMP/no-f-bin/readlink"
ln -s "$REPO_DIR/skills/gone-again" "$CH/.agents/skills/gone-again"
PATH="$TMP/no-f-bin:$PATH" run_chain_install --prune || true
chain_bad=0
for d in "$REPO_DIR"/skills/*/; do
  [[ -f "$CH/.claude/skills/$(basename "$d")/SKILL.md" ]] || chain_bad=1
done
if [[ "$chain_bad" -eq 0 && ! -L "$CH/.agents/skills/gone-again" ]] && [[ -L "$CH/.agents/skills/CODING_FLOW.md" ]] \
   && [[ "$(grep -c 'pruned orphan' "$TMP/out.log")" -eq 1 ]]; then
  ok "chain prune: with a readlink lacking -f, only the dead link is pruned; every live skill link stays"
else
  nope "chain prune: readlink without -f pruned live links or missed the orphan (see $TMP/out.log)"
fi
n_rs="$(cat "$REPO_DIR/bin/flowkit" "$REPO_DIR"/scripts/*.sh "$REPO_DIR"/scripts/lib/*.sh | grep -c '^resolve_self()' || true)"
if [[ "$n_rs" -eq 1 ]] && ! grep -qE '\$\(readlink -f' "$REPO_DIR/scripts/lib/chain.sh"; then
  ok "chain: resolve_self is defined once (bin/flowkit) and chain.sh never calls readlink -f"
else nope "chain: resolve_self defined $n_rs times or readlink -f back in chain.sh"; fi
