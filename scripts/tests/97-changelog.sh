# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit changelog: fragments with the PR read from git, the next version, drift ──

CL="$TMP/changelog"
make_repo "$CL"
cc() { git -C "$CL" -c user.email=t@t.t -c user.name=t -c core.hooksPath=/dev/null "$@"; }
mkdir -p "$CL/changelog.d"
printf '{ "name": "x", "version": "0.3.0" }\n' > "$CL/package.json"
printf '# Changelog\n\n## [Unreleased]\n\n## [0.3.0] - 2026-01-10\n\n- A thing. (#3)\n' > "$CL/CHANGELOG.md"
printf 'Only the folder rules.\n' > "$CL/changelog.d/README.md"
cc add -A; cc commit -qm "chore: release 0.3.0 (#3)"
printf -- '---\nbump: minor\n---\nReports export to CSV. More detail here.\n' > "$CL/changelog.d/csv.md"
cc add -A; cc commit -qm "feat: csv (#41)"
printf -- '---\nimportant: security\n---\nSessions expire after 12 hours. (#99)\n' > "$CL/changelog.d/sess.md"
cc add -A; cc commit -qm "fix: sessions (#42)"
printf 'Not committed yet.\n' > "$CL/changelog.d/wip.md"

"$FLOWKIT" changelog "$CL" > "$TMP/cl1.log" 2>&1; rc=$?
line() { grep -E "$1" "$TMP/cl1.log" | grep -q "$2"; }
if [[ "$rc" -eq 0 ]] && grep -q 'last release 0.3.0 - 2026-01-10' "$TMP/cl1.log" \
   && grep -q 'manifest: package.json 0.3.0' "$TMP/cl1.log" \
   && line 'csv.md' '#41 *minor' && line 'sess.md' '#42 *patch *security' && ! grep -q '#99' "$TMP/cl1.log" \
   && line 'wip.md' 'uncommitted' && ! grep -q 'README.md' "$TMP/cl1.log" \
   && line 'csv.md' 'Reports export to CSV\.$' \
   && grep -q 'next version: 0.4.0 (highest bump: minor)' "$TMP/cl1.log"; then
  ok "changelog: PR from the commit that added the fragment (not its text), first sentence, flags, next version"
else
  nope "changelog: status wrong (rc=$rc, see $TMP/cl1.log)"
fi

printf '{ "name": "x", "version": "0.5.0" }\n' > "$CL/package.json"
printf -- '---\nbump: huge\n---\nX.\n' > "$CL/changelog.d/bad.md"
"$FLOWKIT" changelog "$CL" > "$TMP/cl2.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'package.json says 0.5.0 and CHANGELOG.md has no heading for it' "$TMP/cl2.log" \
   && grep -q "bad.md: bump 'huge'" "$TMP/cl2.log"; then
  ok "changelog: manifest version with no section and an unknown bump are findings (exit 1)"
else
  nope "changelog: drift not flagged (rc=$rc, see $TMP/cl2.log)"
fi

CV="$TMP/changelog-calver"
make_repo "$CV"
mkdir -p "$CV/changelog.d"
today="$(date +%Y.%m.%d)"
printf '# Changelog\n\n## Sin publicar\n\n## v%s\n\n- x\n' "$today" > "$CV/CHANGELOG.md"
printf 'Something.\n' > "$CV/changelog.d/a.md"
"$FLOWKIT" changelog "$CV" > "$TMP/cl3.log" 2>&1
if grep -q "next version: $today.2" "$TMP/cl3.log"; then
  ok "changelog: calver, a second release the same day gets .2"
else
  nope "changelog: calver next version wrong (see $TMP/cl3.log)"
fi

"$FLOWKIT" changelog "$TMP/not-a-repo-xyz" > /dev/null 2>&1; rc=$?
if [[ "$rc" -eq 2 ]]; then ok "changelog: not a git repo exits 2"; else nope "changelog: non-repo exit $rc, want 2"; fi

RV="$TMP/changelog-review"
make_repo "$RV"
rc_() { git -C "$RV" -c user.email=t@t.t -c user.name=t -c core.hooksPath=/dev/null "$@"; }
mkdir -p "$RV/changelog.d"
printf '[build-system]\nrequires = ["x"]\n\n[tool.poetry]\nversion = "9.9.9"\n\n[project]\nname = "x"\nversion = '"'"'1.4.0'"'"'\n' > "$RV/pyproject.toml"
printf '# Changelog\n\n## Sin versión\n\n## [1.4.0] - 2026-01-10\n\n- x\n' > "$RV/CHANGELOG.md"
rc_ add -A; rc_ commit -qm "init"
base="$(git -C "$RV" branch --show-current)"
rc_ checkout -qb feat/a
printf -- '---\r\nbump: minor   # a new capability\r\n---\r\nFeature A.\r\n' > "$RV/changelog.d/a.md"
rc_ add -A; rc_ commit -qm "feat: a"
rc_ checkout -q "$base"
rc_ merge -q --no-ff feat/a -m "Merge pull request #7 from org/feat/a"
printf 'Staged only.\n' > "$RV/changelog.d/staged.md"; rc_ add changelog.d/staged.md
"$FLOWKIT" changelog "$RV" > "$TMP/cl4.log" 2>&1; rc=$?
if [[ "$rc" -eq 0 ]] && grep -q 'manifest: pyproject.toml 1.4.0' "$TMP/cl4.log" \
   && grep -q 'last release 1.4.0' "$TMP/cl4.log" \
   && grep -E 'a\.md' "$TMP/cl4.log" | grep -q '#7 *minor' \
   && grep -E 'staged\.md' "$TMP/cl4.log" | grep -q 'uncommitted'; then
  ok "changelog: [project] version only, accented unreleased label, merge-commit PR, bump with comment/CRLF, staged = uncommitted"
else
  nope "changelog: review cases wrong (rc=$rc, see $TMP/cl4.log)"
fi

# #169: the fragment table must not need `column` (absent on minimal Linux)
rm -f "$CL/changelog.d/bad.md"; printf '{ "name": "x", "version": "0.3.0" }\n' > "$CL/package.json"
rc=0; PATH="$(stub_missing column):$PATH" "$FLOWKIT" changelog "$CL" > "$TMP/cl9.log" 2>&1 || rc=$?
if [[ "$rc" -eq 0 ]] && ! grep -q 'command not found' "$TMP/cl9.log" && grep -E 'csv.md' "$TMP/cl9.log" | grep -q '#41 *minor' \
   && grep -q 'next version: 0.4.0' "$TMP/cl9.log"; then
  ok "changelog: the fragment table prints without the column command"
else nope "changelog: needs column (rc=$rc, see $TMP/cl9.log)"; fi

# #170: changelog --branch wants a fragment when a path under changelog_paths changed
FC="$TMP/changelog-branch"
make_repo "$FC"; git -C "$FC" branch -M main
git_t "$FC" checkout -qb feat/x
fc() { local rc=0; "$FLOWKIT" changelog --branch "$FC" > "$TMP/fc.log" 2>&1 || rc=$?; echo "$rc"; }
mkdir -p "$FC/docs" "$FC/scripts/tests" "$FC/skills/s" "$FC/changelog.d"
printf 'x\n' > "$FC/skills/s/SKILL.md"
r_nokey="$(fc)"; nokey_log="$(cat "$TMP/fc.log")"
# shellcheck disable=SC2016  # backtick fences are literal
printf '## preship config\n\n```yaml\nchangelog_paths:\n  - scripts/\n  - "!scripts/tests/"\n  - skills/\n```\n' > "$FC/CLAUDE.md"
git_t "$FC" add CLAUDE.md; git_t "$FC" commit -qm "chore: config"; rm "$FC/skills/s/SKILL.md"
printf 'x\n' > "$FC/docs/A.md"; printf 'x\n' > "$FC/scripts/tests/t.sh"
r_docs="$(fc)"
printf 'x\n' > "$FC/skills/s/SKILL.md"; git_t "$FC" add -A; git_t "$FC" commit -qm "feat: s"
r_miss="$(fc)"; miss_log="$(cat "$TMP/fc.log")"
printf 'Not a fragment.\n' > "$FC/changelog.d/README.md"
r_readme="$(fc)"
printf 'S does a thing.\n' > "$FC/changelog.d/feat-x.md"
r_frag="$(fc)"
rm "$FC/changelog.d/feat-x.md"; git_t "$FC" commit -q --allow-empty -m "test: s" -m "Changelog: none"
r_none="$(fc)"; none_log="$(cat "$TMP/fc.log")"
git_t "$FC" commit -q --amend --allow-empty -m "test: s" -m "Changelog: none (internal refactor)"
r_reason="$(fc)"; reason_log="$(cat "$TMP/fc.log")"
git_t "$FC" commit -q --amend --allow-empty -m "test: s" -m "Changelog: nonetheless"
r_word="$(fc)"
res="$r_nokey/$r_docs/$r_miss/$r_readme/$r_frag/$r_none/$r_reason/$r_word"
if [[ "$res" == 0/0/1/1/0/0/0/1 ]] && grep -q 'note: no changelog_paths' <<<"$nokey_log" \
   && grep -q 'first: skills/s/SKILL.md' <<<"$miss_log" && grep -q 'ok changelog --branch: Changelog: none$' <<<"$none_log" \
   && grep -qF 'ok changelog --branch: Changelog: none (internal refactor)' <<<"$reason_log"; then
  ok "changelog --branch: no key passes with a note; docs and excluded tests pass; skills/ without a fragment fails; a fragment or 'Changelog: none [reason]' passes and is echoed; 'nonetheless' does not"
else
  nope "changelog --branch: nokey/docs/miss/readme/frag/none/reason/word = $res, want 0/0/1/1/0/0/0/1 ($miss_log)"
fi
