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
jc checkout -q main; jc checkout -q -b sub; jc commit -q --allow-empty -m sub   # PR merged into another branch
jc checkout -q main
git -C "$JN" update-ref refs/remotes/origin/main HEAD
jc worktree add -q -b wip "$TMP/jn-wip" main
echo edit > "$TMP/jn-wip/f.txt"; git -C "$TMP/jn-wip" add f.txt
jc worktree add -q --detach "$TMP/jn-detached" main
jc worktree add -q -b agent-wt "$TMP/jn-agent" main
jc worktree add -q -b scratchy "$TMP/jn-scratch" main
echo new > "$TMP/jn-scratch/notes.txt"                  # untracked only
jc worktree add -q -b unreadable "$TMP/jn-unread" main
jc worktree add -q -b standing "$TMP/jn-here" main
mkdir -p "$TMP/jn-transcripts/p"
printf '{"cwd":"%s"}\n' "$(git -C "$TMP/jn-agent" rev-parse --show-toplevel)" > "$TMP/jn-transcripts/p/s.jsonl"

sq="$(git -C "$JN" rev-parse squashed)" op="$(git -C "$JN" rev-parse open-pr)" sb="$(git -C "$JN" rev-parse sub)"
mkdir -p "$TMP/jn-bin"
cat > "$TMP/jn-bin/gh" <<EOF
#!/bin/sh
printf 'squashed\t#7/merged\t%s\tmain\nopen-pr\t#8/open\t%s\tmain\nmoved-on\t#9/merged\t%s\tmain\nsub\t#10/merged\t%s\tepic\n' "$sq" "$op" "0000000" "$sb"
EOF
chmod +x "$TMP/jn-bin/gh"
before="$(git -C "$JN" for-each-ref refs/heads | wc -l)"

chmod 000 "$TMP/jn-unread/.git"
( cd "$TMP/jn-here" && PATH="$TMP/jn-bin:$PATH" JANITOR_TRANSCRIPTS="$TMP/jn-transcripts" "$FLOWKIT" janitor . ) > "$TMP/jn1.log" 2>&1; rc=$?
chmod 644 "$TMP/jn-unread/.git"
( cd "$TMP/jn-here" && PATH="$(stub_missing rg):$TMP/jn-bin:$PATH" JANITOR_TRANSCRIPTS="$TMP/jn-transcripts" "$FLOWKIT" janitor . ) > "$TMP/jn1-norg.log" 2>&1
if grep -E 'jn-agent$' "$TMP/jn1-norg.log" | grep -q 'verify-recent'; then
  ok "janitor: without a working rg the transcript check falls back to grep"
else
  nope "janitor: without rg the recent-session row was lost"
fi
row() { grep -E "$1" "$TMP/jn1.log" | grep -q "$2"; }
if [[ "$rc" -eq 0 ]] && row ' ff-merged$' ' safe ' && row ' squashed$' ' safe ' \
   && row ' open-pr$' 'hold-open-pr' && row ' moved-on$' ' review ' && row ' lonely$' ' review ' \
   && row 'jn-wip$' 'hold-wip' && row 'jn-detached$' ' safe ' && row 'jn-agent$' 'verify-recent' \
   && row 'jn-scratch$' ' review ' && row 'jn-unread$' 'unanalyzed' && row ' sub$' '#10/merged->epic.* review ' \
   && ! grep -qE '(jn-here|standing)$' "$TMP/jn1.log" \
   && grep -q "git branch -d -- 'ff-merged'" "$TMP/jn1.log" \
   && grep -q "git branch -D -- 'squashed'   # squash-merged as #7/merged" "$TMP/jn1.log" \
   && grep -q "git worktree remove -- '.*jn-detached'" "$TMP/jn1.log" \
   && ! grep -qE "remove -- '.*jn-(wip|agent|scratch|unread)'|branch -[dD] -- '(open-pr|moved-on|lonely|wip|sub)'" "$TMP/jn1.log"; then
  ok "janitor: merged/squash-at-head safe; open PR, tracked edits, untracked files, recent session, unreadable worktree, PR into another base, PR at another head all kept out of safe; the worktree it runs from is skipped"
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
# #169: also without `column` (absent on minimal Linux): the table still prints, aligned
PATH="$(stub_missing column):$TMP/jn-nogh:$PATH" JANITOR_TRANSCRIPTS="$TMP/none" "$FLOWKIT" janitor "$JN" > "$TMP/jn2.log" 2>&1
if grep -q 'PR state not measured' "$TMP/jn2.log" && grep -E ' squashed$' "$TMP/jn2.log" | grep -q unanalyzed \
   && grep -E ' ff-merged$' "$TMP/jn2.log" | grep -q ' safe ' && grep -qE '^   KIND +AGE +MERGED +DIRTY' "$TMP/jn2.log" \
   && ! grep -q 'command not found' "$TMP/jn2.log" \
   && [[ "$(grep -E ' (ff-merged|squashed)$' "$TMP/jn2.log" | awk '{print index($0, $NF)}' | sort -u | wc -l | tr -d ' ')" -eq 1 ]]; then
  ok "janitor: without gh, squash-merged is unanalyzed (never safe) and the gap is named; no column command needed"
else
  nope "janitor: missing PR data not surfaced (see $TMP/jn2.log)"
fi

"$FLOWKIT" janitor "$TMP/not-a-repo-xyz" > "$TMP/jn3.log" 2>&1; rc=$?
if [[ "$rc" -eq 2 ]]; then ok "janitor: not a git repo exits 2"; else nope "janitor: non-repo exit $rc, want 2"; fi

