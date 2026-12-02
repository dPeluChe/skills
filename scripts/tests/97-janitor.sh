# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── janitor: read-only buckets for worktrees and branches; deletes nothing ──

JN="$TMP/janitor"
make_repo "$JN"
git -C "$JN" branch -M main
jc() { git -C "$JN" -c user.email=t@t.t -c user.name=t -c core.hooksPath=/dev/null "$@"; }
jc commit -q --allow-empty -m base
jc branch ff-merged                       # ancestor of main: safe, -d
jc checkout -q -b squashed; jc commit -q --allow-empty -m sq
jc checkout -q main; jc checkout -q -b open-pr; jc commit -q --allow-empty -m op
jc checkout -q main; jc checkout -q -b moved-on; jc commit -q --allow-empty -m mo
jc checkout -q main; jc checkout -q -b lonely; jc commit -q --allow-empty -m lo
jc checkout -q main
git -C "$JN" update-ref refs/remotes/origin/main HEAD
jc worktree add -q -b wip "$TMP/jn-wip" main
echo edit > "$TMP/jn-wip/f.txt"; git -C "$TMP/jn-wip" add f.txt
jc worktree add -q --detach "$TMP/jn-detached" main
jc worktree add -q -b agent-wt "$TMP/jn-agent" main
mkdir -p "$TMP/jn-transcripts/p"
printf '{"cwd":"%s"}\n' "$(git -C "$TMP/jn-agent" rev-parse --show-toplevel)" > "$TMP/jn-transcripts/p/s.jsonl"

sq="$(git -C "$JN" rev-parse squashed)" op="$(git -C "$JN" rev-parse open-pr)"
mkdir -p "$TMP/jn-bin"
cat > "$TMP/jn-bin/gh" <<EOF
#!/bin/sh
printf 'squashed\t#7/merged\t%s\nopen-pr\t#8/open\t%s\nmoved-on\t#9/merged\t%s\n' "$sq" "$op" "0000000"
EOF
chmod +x "$TMP/jn-bin/gh"
before="$(git -C "$JN" for-each-ref refs/heads | wc -l)"

PATH="$TMP/jn-bin:$PATH" JANITOR_TRANSCRIPTS="$TMP/jn-transcripts" "$FLOWKIT" janitor "$JN" > "$TMP/jn1.log" 2>&1; rc=$?
row() { grep -E "$1" "$TMP/jn1.log" | grep -q "$2"; }
if [[ "$rc" -eq 0 ]] && row ' ff-merged$' ' safe ' && row ' squashed$' ' safe ' \
   && row ' open-pr$' 'hold-open-pr' && row ' moved-on$' ' review ' && row ' lonely$' ' review ' \
   && row 'jn-wip$' 'hold-wip' && row 'jn-detached$' ' safe ' && row 'jn-agent$' 'verify-recent' \
   && grep -q "git branch -d 'ff-merged'" "$TMP/jn1.log" \
   && grep -q "git branch -D 'squashed'   # squash-merged as #7/merged" "$TMP/jn1.log" \
   && grep -q "git worktree remove '.*jn-detached'" "$TMP/jn1.log" \
   && ! grep -qE "remove '.*jn-(wip|agent)'|branch -[dD] '(open-pr|moved-on|lonely|wip)'" "$TMP/jn1.log"; then
  ok "janitor: merged/squash-at-head safe, open PR held, tracked edits held, recent agent session held, PR at another head = review"
else
  nope "janitor: wrong buckets (rc=$rc, see $TMP/jn1.log)"
fi

if [[ "$(git -C "$JN" for-each-ref refs/heads | wc -l)" == "$before" ]] && [[ -d "$TMP/jn-detached" ]]; then
  ok "janitor: read-only (no branch or worktree removed)"
else
  nope "janitor: something was deleted"
fi

mkdir -p "$TMP/jn-nogh"
printf '#!/bin/sh\nexit 1\n' > "$TMP/jn-nogh/gh"; chmod +x "$TMP/jn-nogh/gh"
PATH="$TMP/jn-nogh:$PATH" JANITOR_TRANSCRIPTS="$TMP/none" "$FLOWKIT" janitor "$JN" > "$TMP/jn2.log" 2>&1
if grep -q 'PR state not measured' "$TMP/jn2.log" && grep -E ' squashed$' "$TMP/jn2.log" | grep -q unanalyzed \
   && grep -E ' ff-merged$' "$TMP/jn2.log" | grep -q ' safe '; then
  ok "janitor: without gh, squash-merged is unanalyzed (never safe) and the gap is named"
else
  nope "janitor: missing PR data not surfaced (see $TMP/jn2.log)"
fi

"$FLOWKIT" janitor "$TMP/not-a-repo-xyz" > "$TMP/jn3.log" 2>&1; rc=$?
if [[ "$rc" -eq 2 ]]; then ok "janitor: not a git repo exits 2"; else nope "janitor: non-repo exit $rc, want 2"; fi
