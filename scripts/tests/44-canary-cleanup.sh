# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/REPO_DIR come from 00-helpers.sh via the runner
# ── verify canary: Ctrl-C or a dead run never leaves a secret-shaped file or temp index (#264) ──

CC="$TMP/cc/app"; CC_HOOKS="$TMP/cc-hooks"
make_repo "$CC"; mkdir -p "$CC_HOOKS"
# stands in for lefthook: writes each staged canary file into the work tree, then hangs
cat > "$CC_HOOKS/pre-commit" <<'EOF'
#!/bin/bash
git diff --cached --name-only | grep '^flowkit-canary-' | while read -r f; do git show ":$f" > "$f"; done
sleep 30 & echo "$!" > "$CC_SLEEP"; wait
EOF
chmod +x "$CC_HOOKS/pre-commit"
git -C "$CC" config core.hooksPath "$CC_HOOKS"
export CC_SLEEP="$TMP/cc-sleep.pid"
CC_GD="$CC/.git"
cc_left() { find "$CC" "$CC_GD" -maxdepth 1 -name 'flowkit-canary-*' 2>/dev/null | wc -l | tr -d ' '; }

# a kill reaching the verify shell and the hook's child; TERM, since a background job ignores INT
bash -c 'source "$1/scripts/lib/util.sh"; source "$1/scripts/lib/verify.sh"; canary_secret_scan "$2"' \
  _ "$REPO_DIR" "$CC" > /dev/null 2>&1 &
cc_pid=$!
for _ in $(seq 1 300); do [[ -s "$CC_SLEEP" ]] && break; sleep 0.1; done
if [[ -s "$CC_SLEEP" && -f "$CC/flowkit-canary-warmup.txt" ]]; then
  kill -TERM "$cc_pid" 2>/dev/null; kill -TERM "$(cat "$CC_SLEEP")" 2>/dev/null
  for _ in $(seq 1 300); do kill -0 "$cc_pid" 2>/dev/null || break; sleep 0.1; done
  if [[ "$(cc_left)" == 0 ]]; then ok "canary: a kill mid-hook leaves no canary file or temp index"
  else nope "canary: a kill mid-hook left $(cc_left) canary file(s)/index"; fi
else
  nope "canary: the probe never reached the hook (no warm-up file in the work tree)"
fi
kill -KILL "$cc_pid" 2>/dev/null; [[ -s "$CC_SLEEP" ]] && kill -KILL "$(cat "$CC_SLEEP")" 2>/dev/null
wait "$cc_pid" 2>/dev/null

printf 'keep\n' > "$CC/flowkit-canary-keep.txt"
git_t "$CC" add flowkit-canary-keep.txt; git_t "$CC" commit -q -m keep
printf 'x\n' > "$CC/flowkit-canary-dpat.txt"
sleep 30 & cc_live=$!
: > "$CC_GD/flowkit-canary-index.$cc_live"; : > "$CC_GD/flowkit-canary-index.99999999"
( source "$REPO_DIR/scripts/lib/verify.sh"; canary_sweep "$CC" "$CC_GD" "$$" )
if [[ -f "$CC/flowkit-canary-dpat.txt" && -f "$CC_GD/flowkit-canary-index.$cc_live" && ! -e "$CC_GD/flowkit-canary-index.99999999" ]]; then
  ok "canary sweep: drops a dead run's index, leaves a live run's index and work tree alone"
else nope "canary sweep: wrong with another verify still running"; fi
kill "$cc_live" 2>/dev/null; wait "$cc_live" 2>/dev/null
( source "$REPO_DIR/scripts/lib/verify.sh"; canary_sweep "$CC" "$CC_GD" "$$" )
if [[ ! -e "$CC/flowkit-canary-dpat.txt" && -f "$CC/flowkit-canary-keep.txt" && "$(find "$CC_GD" -maxdepth 1 -name 'flowkit-canary-index.*' | wc -l | tr -d ' ')" == 0 ]]; then
  ok "canary sweep: a later verify removes untracked leftovers and keeps a tracked file of the same pattern"
else nope "canary sweep: leftovers not cleaned, or a tracked file removed"; fi
