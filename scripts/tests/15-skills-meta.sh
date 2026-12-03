# shellcheck shell=bash
# shellcheck disable=SC2154  # REPO_DIR/TMP come from the runner
# ── skill metadata: the rules live in chain.sh (flowkit check runs them) ────
# shellcheck source=scripts/lib/chain.sh
source "$REPO_DIR/scripts/lib/chain.sh"

for d in "$REPO_DIR"/skills/*/; do
  probs="$(skill_meta_problems "$d")"
  if [[ -z "$probs" ]]; then
    ok "skill meta: $(basename "$d")"
  else
    nope "skill meta: $(basename "$d"): $(tr '\n' ';' <<<"$probs")"
  fi
done

# the rules fire: an overlong description, a wrong name and a missing allowed-tools
SM="$TMP/skills-meta/bad-skill"
mkdir -p "$SM"
{
  printf -- '---\nname: other-name\ndescription: >\n  Use for <task> work.\n'
  for _ in $(seq 1 30); do printf '  forty characters of trigger text here.\n'; done
  printf -- '---\n\n# body\n'
} > "$SM/SKILL.md"
probs="$(skill_meta_problems "$SM")"
if grep -q 'chars > 1024' <<<"$probs" && grep -q 'name must match' <<<"$probs" \
   && grep -q 'no allowed-tools' <<<"$probs" && grep -q 'has < or >' <<<"$probs"; then
  ok "skill meta: a bad skill is reported (length, name, allowed-tools, angle brackets)"
else
  nope "skill meta: rules did not fire on the bad fixture: $probs"
fi

# name format: uppercase and a reserved word are reported
for bad in Bad_Name my-claude-skill; do
  BN="$TMP/skills-meta/$bad"; mkdir -p "$BN"
  printf -- '---\nname: %s\ndescription: x\nallowed-tools: Read\n---\n' "$bad" > "$BN/SKILL.md"
  if grep -qE 'lowercase letters|reserved word' <<<"$(skill_meta_problems "$BN")"; then
    ok "skill meta: name '$bad' is reported"
  else
    nope "skill meta: name '$bad' passed the format check"
  fi
done

# reference routing: a dangling pointer and an orphan file are both reported
RF="$TMP/skills-meta/ref-skill"
mkdir -p "$RF/references"
printf -- '---\nname: ref-skill\ndescription: x\nallowed-tools: Read\n---\nLoad references/gone.md.\n' > "$RF/SKILL.md"
: > "$RF/references/orphan.md"
probs="$(skill_meta_problems "$RF")"
if grep -q 'gone.md, which does not exist' <<<"$probs" && grep -q 'orphan.md is not named' <<<"$probs"; then
  ok "skill meta: dangling and orphan references are reported"
else
  nope "skill meta: reference checks did not fire: $probs"
fi

# the template passes as is once copied under its own name, and carries both eval kinds
TP="$TMP/skills-meta/my-skill-name"
cp -R "$REPO_DIR/template" "$TP"
probs="$(skill_meta_problems "$TP")"
ttags="$(grep -hE '^tags:' "$TP"/evals/*/case.yaml 2>/dev/null)" || true
if [[ -z "$probs" ]] && grep -q 'tags: \[my-skill-name\]' <<<"$ttags" \
   && grep -q 'tags: \[my-skill-name, negative\]' <<<"$ttags" && grep -q '^Not \|, not \| Not ' "$TP/SKILL.md"; then
  ok "skill meta: template passes as is, with a Not clause and a behavior plus negative eval"
else
  nope "skill meta: template: ${probs:-missing eval skeleton or Not clause}"
fi

# every skill has a behavior case and a negative-trigger case, and is in the suite-wide
# no-skill guard
tags="$(grep -hE '^tags:' "$REPO_DIR"/evals/*/case.yaml 2>/dev/null)"
pos="$(grep -v negative <<<"$tags")"; neg="$(grep negative <<<"$tags")"
guard="$(cat "$REPO_DIR"/evals/no-skill-on-bugfix/graders/no-skill.md 2>/dev/null)"
tagged() { grep -qE "[[ ,]$2[],]" <<<"$1"; }
for d in "$REPO_DIR"/skills/*/; do
  s="$(basename "$d")"
  if tagged "$pos" "$s"; then ok "skill evals: $s"; else nope "skill evals: $s has no behavior case tagged with its name"; fi
  if tagged "$neg" "$s"; then ok "skill evals: $s negative"; else nope "skill evals: $s has no negative case (tags: [$s, negative])"; fi
  if grep -qE "[:|]${s}[|)]" <<<"$guard"; then ok "skill evals: $s in no-skill guard"; else nope "skill evals: $s missing from evals/no-skill-on-bugfix/graders/no-skill.md"; fi
done

# both READMEs list every skill, so the Spanish twin cannot fall behind
for d in "$REPO_DIR"/skills/*/; do
  s="$(basename "$d")"
  for readme in README.md README.es.md; do
    if grep -qF "](./skills/$s/)" "$REPO_DIR/$readme" 2>/dev/null; then ok "readme: $s in $readme"; else nope "readme: $s has no row in $readme"; fi
  done
done
