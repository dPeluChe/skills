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
printf '.gitignore\r\nREADME.md\nrepos.txt\nlefthook.yml\n.workspace-allowed' > "$WS/.workspace-allowed"
# shellcheck disable=SC2016  # literal hook text
printf 'pre-commit:\n  jobs:\n    - name: lock-root\n      run: test "$WORKSPACE_INDEX" = 1\n' > "$WS/lefthook.yml"
printf '# ws\n- alpha: api\n- beta: web\n' > "$WS/README.md"
git_t "$WS" add -A; git_t "$WS" commit -qm index
fake_lock_stub "$WS"

"$FLOWKIT" workspace-health "$WS" > "$TMP/wh1.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'ok workspace-health: the root indexes 2 sub-repos' "$TMP/wh1.log" && ! grep -q 'note:' "$TMP/wh1.log"; then
  ok "workspace-health: a full workspace is clean (repos.txt with CRLF, inline comment, no final newline, mixed case; SSH alias remote)"
else
  nope "workspace-health: healthy workspace flagged (rc=$rc, see $TMP/wh1.log): $(tr "\n" "|" < "$TMP/wh1.log")"
fi

"$FLOWKIT" workspace-health "$WS/alpha" > "$TMP/wh2.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q -- '/wh-ws, 2 sub-repos)' "$TMP/wh2.log"; then
  ok "workspace-health: run from inside a sub-repo, it checks the workspace around it"
else
  nope "workspace-health: did not climb to the workspace (rc=$rc, see $TMP/wh2.log): $(tr "\n" "|" < "$TMP/wh2.log")"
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
  nope "workspace-health: drift not caught (rc=$rc, missing:$m, see $TMP/wh3.log): $(tr "\n" "|" < "$TMP/wh3.log")"
fi

make_repo "$TMP/wh-plain"; mkdir -p "$TMP/wh-plain/leftover/.git/hooks"
"$FLOWKIT" workspace-health "$TMP/wh-plain" > /dev/null 2>&1; rc=$?
if [[ "$rc" -eq 2 ]]; then ok "workspace-health: a repo with no sub-repos exits 2 (not a workspace; a stray .git/hooks is no sub-repo)"; else nope "workspace-health: plain repo exit $rc, want 2"; fi

make_repo "$TMP/wh-projects"; make_repo "$TMP/wh-projects/one"; make_repo "$TMP/wh-projects/two"
printf 'pre-commit:\n  jobs:\n    - name: lock-root\n' > "$TMP/wh-projects/lefthook.yml"
"$FLOWKIT" workspace-health "$TMP/wh-projects/one" > "$TMP/wh4.log" 2>&1; rc=$?
if [[ "$rc" -eq 2 ]] && grep -q 'not a workspace' "$TMP/wh4.log"; then
  ok "workspace-health: a project inside a plain repo of projects does not climb (a lock-root job alone does not make it a workspace)"
else
  nope "workspace-health: climbed into an undeclared parent (rc=$rc, see $TMP/wh4.log): $(tr "\n" "|" < "$TMP/wh4.log")"
fi

WE="$TMP/wh-empty-allow"; mkdir -p "$WE"; git -C "$WE" init -q; make_repo "$WE/one"
git -C "$WE/one" remote add origin https://github.com/acme/one.git
printf '*\n!.gitignore\n!.workspace-allowed\n' > "$WE/.gitignore"; printf '# nothing yet\n' > "$WE/.workspace-allowed"
git_t "$WE" add -A; git_t "$WE" commit -qm index
"$FLOWKIT" workspace-health "$WE" > "$TMP/wh5.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'x tracked outside .workspace-allowed: .gitignore .workspace-allowed' "$TMP/wh5.log" && ! grep -q 'unbound' "$TMP/wh5.log"; then
  ok "workspace-health: an allowlist with only comments allows nothing (no unbound-array crash)"
else
  nope "workspace-health: comment-only allowlist (rc=$rc, see $TMP/wh5.log): $(tr "\n" "|" < "$TMP/wh5.log")"
fi

# formats (#352): a clone URL in repos.txt is its owner/name; an allowlist glob admits what it names
WF="$TMP/wh-formats"; mkdir -p "$WF"; git -C "$WF" init -q; make_repo "$WF/api"
git -C "$WF/api" remote add origin https://github.com/Acme/API.git
printf '*\n!.gitignore\n!.workspace-allowed\n!repos.txt\n!README.md\n' > "$WF/.gitignore"
printf 'api https://github.com/acme/api.git\n' > "$WF/repos.txt"
printf '.gitignore\n.workspace-allowed\nrepos.txt\nREADME.md\ndocs/*/*.md\n' > "$WF/.workspace-allowed"
printf '# ws\n- api\n' > "$WF/README.md"; mkdir -p "$WF/docs/adr"; printf 'x\n' > "$WF/docs/adr/one.md"; printf 'x\n' > "$WF/docs/top.md"
git_t "$WF" add -A; git_t "$WF" add -f docs/adr/one.md; git_t "$WF" commit -qm index
"$FLOWKIT" workspace-health "$WF" > "$TMP/wh6.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && ! grep -q 'repos.txt says\|tracked outside' "$TMP/wh6.log"; then
  ok "workspace-health: repos.txt with a full .git clone URL matches its origin; docs/*/*.md in the allowlist admits docs/adr/one.md"
else
  nope "workspace-health: formats flagged (rc=$rc, see $TMP/wh6.log): $(tr "\n" "|" < "$TMP/wh6.log")"
fi
git_t "$WF" add -f docs/top.md; git_t "$WF" commit -qm top
"$FLOWKIT" workspace-health "$WF" > "$TMP/wh7.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'x tracked outside .workspace-allowed: docs/top.md' "$TMP/wh7.log"; then
  ok "workspace-health: an allowlist glob stops at / (docs/*/*.md does not admit docs/top.md)"
else
  nope "workspace-health: glob crossed a folder (rc=$rc, see $TMP/wh7.log): $(tr "\n" "|" < "$TMP/wh7.log")"
fi

# an empty workspace (#352): the contract with no clones yet is checked, not exit 2
WN="$TMP/wh-none"; make_repo "$WN"
printf '*\n!.gitignore\n!.workspace-allowed\n!repos.txt\n!lefthook.yml\n' > "$WN/.gitignore"
printf '.gitignore\n.workspace-allowed\nrepos.txt\nlefthook.yml\n' > "$WN/.workspace-allowed"
printf '# folder repo\napi acme/api\n' > "$WN/repos.txt"
# shellcheck disable=SC2016  # literal hook text
printf 'pre-commit:\n  jobs:\n    - name: lock-root\n      run: test "$WORKSPACE_INDEX" = 1\n' > "$WN/lefthook.yml"
git_t "$WN" add -A; git_t "$WN" commit -qm index; fake_lock_stub "$WN"
"$FLOWKIT" workspace-health "$WN" > "$TMP/wh8.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/wh8.log" 'empty workspace: no sub-repos cloned yet' 'repos.txt lists api (acme/api), not cloned here' \
  'ok workspace-health: empty workspace, ready to index 1 listed sub-repo(s)')"
if [[ "$rc" -eq 0 && -z "$m" ]]; then
  ok "workspace-health: a root with the contract and no clones is an empty workspace (exit 0, lists what to clone)"
else
  nope "workspace-health: empty workspace (rc=$rc, missing:$m, see $TMP/wh8.log): $(tr "\n" "|" < "$TMP/wh8.log")"
fi
rm -f "$WN/.git/hooks/pre-commit"
"$FLOWKIT" workspace-health "$WN" > "$TMP/wh9.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'x lock-root job in lefthook.yml, but git runs no pre-commit stub' "$TMP/wh9.log"; then
  ok "workspace-health: an empty workspace whose lock git never runs is a finding (exit 1)"
else
  nope "workspace-health: empty workspace with an inactive lock (rc=$rc, see $TMP/wh9.log): $(tr "\n" "|" < "$TMP/wh9.log")"
fi
