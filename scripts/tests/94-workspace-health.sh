# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit workspace-health: root indexes sub-repos, repos.txt in step, allowlist, map ──

WS="$TMP/wh-ws"
mkdir -p "$WS"; git -C "$WS" init -q
for r in alpha beta; do
  make_repo "$WS/$r"
  [[ "$r" == alpha ]] && url="git@github-work:acme/alpha.git/" || url="https://github.com/acme/$r.git"
  git -C "$WS/$r" remote add origin "$url"
  printf 'lefthook\n' > "$WS/$r/lefthook.yml"; printf '# %s\n' "$r" > "$WS/$r/CLAUDE.md"
  git_t "$WS/$r" add -A; git_t "$WS/$r" commit -qm docs
done
printf '*\n!.gitignore\n!README.md\n!repos.txt\n!lefthook.yml\n!.workspace-allowed\n' > "$WS/.gitignore"
printf 'alpha Acme/Alpha   # api\r\nbeta  acme/beta' > "$WS/repos.txt"
printf '.gitignore\nREADME.md\nrepos.txt\nlefthook.yml\n.workspace-allowed\n' > "$WS/.workspace-allowed"
# shellcheck disable=SC2016  # literal hook text
printf 'pre-commit:\n  jobs:\n    - name: lock-root\n      run: test "$WORKSPACE_INDEX" = 1\n' > "$WS/lefthook.yml"
printf '# ws\n- alpha: api\n- beta: web\n' > "$WS/README.md"
git_t "$WS" add -A; git_t "$WS" commit -qm index

"$FLOWKIT" workspace-health "$WS" > "$TMP/wh1.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'ok workspace-health: the root indexes 2 sub-repos' "$TMP/wh1.log" && ! grep -q 'note:' "$TMP/wh1.log"; then
  ok "workspace-health: a full workspace is clean (repos.txt with CRLF, inline comment, no final newline, mixed case; SSH alias remote)"
else
  nope "workspace-health: healthy workspace flagged (rc=$rc, see $TMP/wh1.log)"
fi

"$FLOWKIT" workspace-health "$WS/alpha" > "$TMP/wh2.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q -- '/wh-ws, 2 sub-repos)' "$TMP/wh2.log"; then
  ok "workspace-health: run from inside a sub-repo, it checks the workspace around it"
else
  nope "workspace-health: did not climb to the workspace (rc=$rc, see $TMP/wh2.log)"
fi

make_repo "$WS/gamma"; make_repo "$WS/delta"; git -C "$WS/delta" remote add origin "https://github.com/acme/other.git"
printf 'alpha acme/alpha\nbeta  acme/wrong\ndelta acme/delta\nzeta acme/zeta\n' > "$WS/repos.txt"
printf 'x\n' > "$WS/stray.txt"; git_t "$WS" add -f stray.txt
printf '!gamma/\n' >> "$WS/.gitignore"
git_t "$WS" add .gitignore repos.txt; git_t "$WS" commit -qm drift
"$FLOWKIT" workspace-health "$WS" > "$TMP/wh3.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/wh3.log" 'x not ignored by the root: gamma' 'x gamma has no origin remote' \
  'x beta: repos.txt says acme/wrong, origin is acme/beta' 'x delta: repos.txt says acme/delta, origin is acme/other' \
  'x gamma is a sub-repo missing from repos.txt' 'repos.txt lists zeta, not cloned here' \
  'x tracked outside .workspace-allowed: stray.txt' 'root docs never name: delta gamma')"
if [[ "$rc" -eq 1 && -z "$m" ]]; then
  ok "workspace-health: loose sub-repo, no remote, repos.txt drift both ways, forced-in file are findings"
else
  nope "workspace-health: drift not caught (rc=$rc, missing:$m, see $TMP/wh3.log)"
fi

make_repo "$TMP/wh-plain"
"$FLOWKIT" workspace-health "$TMP/wh-plain" > /dev/null 2>&1; rc=$?
if [[ "$rc" -eq 2 ]]; then ok "workspace-health: a repo with no sub-repos exits 2 (not a workspace)"; else nope "workspace-health: plain repo exit $rc, want 2"; fi

make_repo "$TMP/wh-projects"; make_repo "$TMP/wh-projects/one"; make_repo "$TMP/wh-projects/two"
printf 'pre-commit:\n  jobs:\n    - name: lock-root\n' > "$TMP/wh-projects/lefthook.yml"
"$FLOWKIT" workspace-health "$TMP/wh-projects/one" > "$TMP/wh4.log" 2>&1; rc=$?
if [[ "$rc" -eq 2 ]] && grep -q 'not a workspace' "$TMP/wh4.log"; then
  ok "workspace-health: a project inside a plain repo of projects does not climb (a lock-root job alone does not make it a workspace)"
else
  nope "workspace-health: climbed into an undeclared parent (rc=$rc, see $TMP/wh4.log)"
fi
