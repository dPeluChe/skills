# shellcheck shell=bash
# shellcheck disable=SC2154  # REPO_DIR/TMP come from the runner
# ── skill markdown: tables render (templates too: agents copy them), prose is English ──
if ! command -v python3 >/dev/null 2>&1; then
  echo "· python3 not found -- skill markdown lint skipped (non-fatal)"
else
  LINT="$REPO_DIR/scripts/lib/md_lint.py"
  mdfiles=()
  while IFS= read -r f; do mdfiles+=("$REPO_DIR/$f"); done < <(git -C "$REPO_DIR" ls-files 'skills/*.md' 'skills/**/*.md' 'template/*.md' 'template/**/*.md' README.md README.es.md AGENTS.md CONTRIBUTING.md FLOW_CLAUDE.md)
  if out="$(python3 -I "$LINT" "${mdfiles[@]}")"; then
    ok "skill markdown: ${#mdfiles[@]} files, tables render, no Spanish prose outside quotes, long references have Contents, no paragraph shared between SKILL.md files"
    [[ -n "$out" ]] && echo "· skill markdown warnings (non-fatal): $(tr '\n' ';' <<<"${out//$REPO_DIR\//}")"
  else
    nope "skill markdown: $(tr '\n' ';' <<<"${out//$REPO_DIR\//}")"
  fi
  ML="$TMP/md-lint"; mkdir -p "$ML"
  cat > "$ML/bad.md" <<'MD'
# x

| A | B |
| a | b |

```
| A | B |
|---|---|
| a | b | c |
```

Revisa que los archivos esten listos.

Trigger: "revisa las reglas de codigo".

> que hay pendiente para hoy
MD
  out="$(python3 -I "$LINT" "$ML/bad.md")"
  if grep -q ':3: table without a separator' <<<"$out" && grep -q ':9: table row has 3 cells' <<<"$out" \
     && grep -q ':12: Spanish outside quotes' <<<"$out" && [[ "$(grep -c Spanish <<<"$out")" -eq 1 ]]; then
    ok "skill markdown lint: missing separator, uneven fenced row and bare Spanish found; quoted and > examples pass"
  else
    nope "skill markdown lint: rules did not fire as expected: $out"
  fi
  mkdir -p "$ML/a/references" "$ML/b"
  cat > "$ML/tilde.md" <<'MD'
# x

~~~
| A | B |
|---|---|
| a | b | c |
~~~

````markdown
```
Revisa que los archivos esten listos.
```
````

Revisa que los archivos esten listos.
MD
  out="$(python3 -I "$LINT" "$ML/tilde.md")" || true
  if grep -q ':6: table row has 3 cells' <<<"$out" && grep -q ':15: Spanish outside quotes' <<<"$out" \
     && [[ "$(grep -c Spanish <<<"$out")" -eq 1 ]]; then
    ok "skill markdown lint: ~~~ and four-backtick fences are fences (table checked, Spanish inside skipped, nested \`\`\` does not close)"
  else
    nope "skill markdown lint: ~~~ or long fences misread: $out"
  fi
  { echo "# long"; for n in $(seq 1 101); do echo "line $n"; done; } > "$ML/a/references/long.md"
  para="This paragraph is long enough to count as a copy when two skills carry it word for word."
  { printf -- '---\nname: a\n---\n\n%s\n\n' "$para"; for n in $(seq 1 1600); do echo "filler line $n of the body"; done; } > "$ML/a/SKILL.md"
  printf -- '---\nname: b\n---\n\n%s\n' "$para" > "$ML/b/SKILL.md"
  out="$(python3 -I "$LINT" "$ML/a/references/long.md" "$ML/a/SKILL.md" "$ML/b/SKILL.md")" || true
  if grep -q 'long.md:1: reference over 100 lines without a ## Contents' <<<"$out" \
     && grep -q 'b/SKILL.md: paragraph also in' <<<"$out" && grep -q '^WARN .*a/SKILL.md: body ~' <<<"$out"; then
    ok "skill markdown lint: missing ## Contents, a paragraph shared by two SKILL.md and a body over budget are reported"
  else
    nope "skill markdown lint: Contents, duplicate or budget rule did not fire: $out"
  fi
fi

# FLOW_CLAUDE.md loads in every session of every wired repo: one line per rule, detail in the skills
cap=1500
flow_bytes="$(wc -c < "$REPO_DIR/FLOW_CLAUDE.md" | tr -d ' ')"
if [[ "$flow_bytes" -le "$cap" ]]; then
  ok "FLOW_CLAUDE.md: $flow_bytes bytes, within the $cap-byte cap"
else
  nope "FLOW_CLAUDE.md: $flow_bytes bytes, over the $cap-byte cap (move detail to the skill it points to)"
fi

# skills, evals and templates name no vetted person, client or private project, and no personal home path (#249)
if command -v python3 >/dev/null 2>&1; then
  PT="$REPO_DIR/scripts/lib/public_terms.py"; PH="$REPO_DIR/scripts/tests/public-terms.sha256"
  pub=()
  while IFS= read -r f; do pub+=("$REPO_DIR/$f"); done < <(git -C "$REPO_DIR" ls-files skills evals template | grep -v '^evals/results/')
  printf 'Built for Zorblax Quintano.\nRun it from /Users/jdoe/src, or /Users/<you>/src.\n' > "$TMP/pt-bad.md"
  if out="$(python3 -I "$PT" "$PH" "${pub[@]}")" && ! python3 -I "$PT" "$PH" "$TMP/pt-bad.md" > "$TMP/pt-bad.log" \
     && [[ "$(grep -c 'a vetted term' "$TMP/pt-bad.log")" == 1 ]] && grep -q ':2: a personal home path' "$TMP/pt-bad.log"; then
    ok "skills, evals, templates: ${#pub[@]} files name no vetted term (hashed list) and no personal home path"
  else
    nope "public files: vetted term or home path: $(tr '\n' ';' <<<"${out//$REPO_DIR\//}") $(tr '\n' ';' < "$TMP/pt-bad.log")"
  fi
fi
