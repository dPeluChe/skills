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
