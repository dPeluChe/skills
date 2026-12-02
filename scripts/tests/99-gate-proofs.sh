# shellcheck shell=bash
# shellcheck disable=SC2154,SC2016  # TMP/REPO_DIR/FLOWKIT from 00-helpers.sh; backticks are literal markdown
# ── flowkit gate runs the repo's `checks:` and the `required_proofs` whose glob
#    matches a changed file; docs-health finds links, ignored docs, make targets ──

GATE="$REPO_DIR/scripts/gate.sh"
GP="$TMP/gate-proofs"
make_repo "$GP"
git -C "$GP" branch -M main
git -C "$GP" update-ref refs/remotes/origin/main HEAD
printf '# t\n\n## preship config\n\n```yaml\n%s\n```\n' "lint: true
checks:
  - echo check-one   # why
  - \"false\"
required_proofs:
  - when: \"convex/mcp*\"
    run: echo proof-mcp-ran
  - when: 'docs/*'      # nothing under docs changes
    run: echo proof-docs-ran
  - when: \"{api/*,convex/{brands*,mcpS*}}\"
    run: echo proof-brace-ran
  - run: echo proof-always-ran
test: true" > "$GP/CLAUDE.md"
mkdir -p "$GP/convex"
echo x > "$GP/convex/mcpServer.ts"
git -C "$GP" checkout -q -b feat
git -C "$GP" add -A
git -C "$GP" -c core.hooksPath=/dev/null -c user.email=t@t.t -c user.name=t commit -qm work

( bash "$GATE" "$GP" ) > "$TMP/gp1.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q '^ok check: echo check-one$' "$TMP/gp1.log" \
   && grep -q '^x check: false$' "$TMP/gp1.log" && ! grep -q '^[-ox]* proof (' "$TMP/gp1.log"; then
  ok "gate: every checks: entry runs (comment and quotes stripped), a red one fails, proofs wait for --proofs"
else
  nope "gate: checks: list wrong (rc=$rc, see $TMP/gp1.log)"
fi

( bash "$GATE" --full "$GP" ) > "$TMP/gp2.log" 2>&1
if grep -q '^ok proof (convex/mcp\*): echo proof-mcp-ran$' "$TMP/gp2.log" \
   && grep -q '^- proof (docs/\*): no changed file matches' "$TMP/gp2.log" \
   && grep -q '^ok proof (always): echo proof-always-ran$' "$TMP/gp2.log" \
   && grep -q '^ok proof ({api/\*,convex/{brands\*,mcpS\*}}): echo proof-brace-ran$' "$TMP/gp2.log" \
   && grep -q '^ok test: true' "$TMP/gp2.log"; then
  ok "gate --full: a proof runs when its glob matches a changed file, is skipped otherwise, no when = always, {a,b} braces expand"
else
  nope "gate --full: required_proofs wrong (see $TMP/gp2.log)"
fi

echo y > "$GP/docs-note.txt"; mkdir -p "$GP/docs"; echo y > "$GP/docs/x.md"
git -C "$GP" add docs/x.md
( bash "$GATE" --proofs "$GP" ) > "$TMP/gp3.log" 2>&1
if grep -q '^ok proof (docs/\*): echo proof-docs-ran$' "$TMP/gp3.log" && ! grep -q '^ok test' "$TMP/gp3.log"; then
  ok "gate --proofs: staged changes count as changed files; build/test stay off"
else
  nope "gate --proofs: working-tree change not matched (see $TMP/gp3.log)"
fi

# review round: column-0 lists, "#" inside quotes, ** at depth 0, untracked files, a proof with no run:
GQ="$TMP/gate-proofs-edge"
make_repo "$GQ"
git -C "$GQ" branch -M main
git -C "$GQ" update-ref refs/remotes/origin/main HEAD
printf '# t\n\n## preship config\n\n```yaml\n%s\n```\n' "lint: true
checks:
- \"echo 'a # b'\"   # the comment goes, the quoted # stays
required_proofs:
- when: \"src/**/*.ts\"
  run: echo proof-depth0
- when: new/*
  run: echo proof-untracked
- when: x/*
  cmd: echo typo" > "$GQ/CLAUDE.md"
mkdir -p "$GQ/src" "$GQ/new"
echo x > "$GQ/src/a.ts"
git -C "$GQ" checkout -q -b feat
git -C "$GQ" add -A
git -C "$GQ" -c core.hooksPath=/dev/null -c user.email=t@t.t -c user.name=t commit -qm work
echo y > "$GQ/new/f.txt"
( bash "$GATE" --proofs "$GQ" ) > "$TMP/gq1.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -qF "ok check: echo 'a # b'" "$TMP/gq1.log" \
   && grep -q '^ok proof (src/\*\*/\*\.ts): echo proof-depth0$' "$TMP/gq1.log" \
   && grep -q '^ok proof (new/\*): echo proof-untracked$' "$TMP/gq1.log" \
   && grep -q '^x proof (x/\*): no run: command' "$TMP/gq1.log"; then
  ok "gate: column-0 lists, quoted #, ** at depth 0 and untracked files match; a proof with no run: fails loudly"
else
  nope "gate: parser edge cases wrong (rc=$rc, see $TMP/gq1.log)"
fi

# ── docs-health ──
DH="$TMP/docs-health"
make_repo "$DH"
mkdir -p "$DH/docs/GUIDES" "$DH/docs/JOURNAL" "$DH/docs/secret"
printf 'build:\n\ttrue\n' > "$DH/Makefile"
printf 'docs/secret/\n' > "$DH/.gitignore"
cat > "$DH/README.md" <<'MD'
See [the guide](docs/GUIDES/SETUP.md#install) and [gone](docs/GUIDES/GONE.md).
Run `make build`, then `make deploy`. Site: [home](https://x.dev) and [top](#top).
Other repo: `docs/OTHER_REPO.md`.
```
[in a fence](docs/NOPE.md)
```
MD
echo '# setup' > "$DH/docs/GUIDES/SETUP.md"
echo '[old](../GUIDES/REMOVED.md)' > "$DH/docs/JOURNAL/OLD.md"
echo '# hidden' > "$DH/docs/secret/PLAN.md"
git -C "$DH" add -A
"$FLOWKIT" docs-health "$DH" > "$TMP/dh1.log" 2>&1; rc=$?
if [[ "$rc" -eq 1 ]] && grep -q 'README.md:1: link to docs/GUIDES/GONE.md (missing)' "$TMP/dh1.log" \
   && ! grep -q 'SETUP.md' "$TMP/dh1.log" \
   && grep -q '`make deploy` (no such target' "$TMP/dh1.log" && ! grep -q '`make build`' "$TMP/dh1.log" \
   && grep -q 'docs/secret/PLAN.md: ignored by git' "$TMP/dh1.log" \
   && grep -q 'README.md:3: `docs/OTHER_REPO.md`' "$TMP/dh1.log" \
   && ! grep -qE 'NOPE|REMOVED|x\.dev|#top' "$TMP/dh1.log" \
   && grep -q '^x docs-health: 3 finding' "$TMP/dh1.log"; then
  ok "docs-health: broken link, missing make target, ignored doc found; fences, URLs, anchors, history skipped; prose paths are notes"
else
  nope "docs-health: wrong findings (rc=$rc, see $TMP/dh1.log)"
fi

sed -i.bak 's/ and \[gone\](docs\/GUIDES\/GONE.md)//; s/, then `make deploy`//' "$DH/README.md"; rm -f "$DH/README.md.bak"
printf 'docs/secret/*.tmp\n' > "$DH/.gitignore"
git -C "$DH" add -A
if "$FLOWKIT" docs-health "$DH" > "$TMP/dh2.log" 2>&1 && grep -q '^ok docs-health' "$TMP/dh2.log"; then
  ok "docs-health: a repaired repo passes (exit 0)"
else
  nope "docs-health: repaired repo still red (see $TMP/dh2.log)"
fi

"$FLOWKIT" docs-health "$TMP/not-a-repo-xyz" > "$TMP/dh3.log" 2>&1; rc=$?
if [[ "$rc" -eq 2 ]]; then
  ok "docs-health: not a git repo exits 2 (not run, never clean)"
else
  nope "docs-health: non-repo exit code $rc, want 2 (see $TMP/dh3.log)"
fi
