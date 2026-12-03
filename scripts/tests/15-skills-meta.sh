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
   && grep -q 'no allowed-tools' <<<"$probs" && grep -q 'has < or >' <<<"$probs" \
   && grep -q "no 'Not <sibling>" <<<"$probs"; then
  ok "skill meta: a bad skill is reported (length, name, allowed-tools, angle brackets, Not clause)"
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
ttags="$(cat "$TP"/evals/*/case.yaml 2>/dev/null)"
if [[ -z "$probs" ]] && grep -qF 'tags: [my-skill-name]' <<<"$ttags" && grep -qF 'tags: [my-skill-name, negative]' <<<"$ttags"; then
  ok "skill meta: template passes as is, with a behavior and a negative eval"
else
  nope "skill meta: template: ${probs:-eval skeleton missing}"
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

# #170: the skill count written in prose and manifests is the number of skills/*, and each
# manifest names every skill; the count goes stale whenever a skill lands and one place is missed
NUMW="one:1 two:2 three:3 four:4 five:5 six:6 seven:7 eight:8 nine:9 ten:10 eleven:11 twelve:12
thirteen:13 fourteen:14 fifteen:15 sixteen:16 seventeen:17 eighteen:18 nineteen:19 twenty:20
uno:1 dos:2 tres:3 cuatro:4 cinco:5 seis:6 siete:7 ocho:8 nueve:9 diez:10 once:11 doce:12
trece:13 catorce:14 quince:15 dieciseis:16 dieciséis:16 diecisiete:17 dieciocho:18
diecinueve:19 veinte:20"
skill_count_problems() { # $1 = repo dir -> one line per stale count or unnamed skill
  local root="$1" n=0 d s f hit w num words
  for d in "$root"/skills/*/; do [[ -d "$d" ]] && n=$((n + 1)); done
  words="$(for w in $NUMW; do printf '%s|' "${w%%:*}"; done)[0-9]+"
  for f in README.md README.es.md docs/GUIDES/FLOWKIT.md .claude-plugin/marketplace.json .claude-plugin/plugin.json; do
    [[ -f "$root/$f" ]] || continue
    while IFS= read -r hit; do
      hit="$(sed -E 's/^[^[:alnum:]]+//' <<<"$hit")"
      [[ -z "$hit" ]] && continue
      w="$(awk '{print tolower($1)}' <<<"$hit")"
      num=""; for s in $NUMW; do [[ "${s%%:*}" == "$w" ]] && num="${s#*:}"; done
      [[ "$w" =~ ^[0-9]+$ ]] && num="$w"
      [[ "$num" == "$n" ]] || echo "$f says '$hit', skills/ has $n"
    done < <(grep -oiE "(^|[^[:alpha:]])($words)( agent)? [*]*skills" "$root/$f")
  done
  for f in .claude-plugin/marketplace.json .claude-plugin/plugin.json; do
    [[ -f "$root/$f" ]] || continue
    for d in "$root"/skills/*/; do
      s="$(basename "$d")"
      grep -qE "(^|[^a-z-])$s([^a-z-]|$)" "$root/$f" || echo "$f does not name $s"
    done
  done
}
probs="$(skill_count_problems "$REPO_DIR")"
if [[ -z "$probs" ]]; then ok "skill count: READMEs, FLOWKIT.md and manifests match skills/*"
else nope "skill count: $(tr '\n' ';' <<<"$probs")"; fi

SC="$TMP/skills-meta/count"
mkdir -p "$SC/skills/a" "$SC/skills/b" "$SC/.claude-plugin"
printf 'Ships three **skills** and all two skills.\n' > "$SC/README.md"
printf 'Trae dos **skills**.\n' > "$SC/README.es.md"
printf '{ "description": "Two agent skills: a." }\n' > "$SC/.claude-plugin/marketplace.json"
probs="$(skill_count_problems "$SC")"
if grep -qF "README.md says 'three **skills'" <<<"$probs" && ! grep -q 'README.es.md' <<<"$probs" \
   && grep -q 'marketplace.json does not name b' <<<"$probs" && [[ "$(grep -c . <<<"$probs")" == 2 ]]; then
  ok "skill count: a stale number and a skill missing from a manifest are reported"
else
  nope "skill count: fixture not reported as expected: $probs"
fi
