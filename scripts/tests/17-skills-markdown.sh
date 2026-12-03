# shellcheck shell=bash
# shellcheck disable=SC2154  # REPO_DIR/TMP come from the runner
# ── skill markdown: tables render (templates too: agents copy them), prose is English ──
if ! command -v python3 >/dev/null 2>&1; then
  echo "· python3 not found -- skill markdown lint skipped (non-fatal)"
else
  LINT="$REPO_DIR/scripts/lib/md_lint.py"
  mdfiles=()
  while IFS= read -r f; do mdfiles+=("$REPO_DIR/$f"); done < <(git -C "$REPO_DIR" ls-files 'skills/*.md' 'skills/**/*.md' template/SKILL.md README.md AGENTS.md CONTRIBUTING.md)
  if out="$(python3 -I "$LINT" "${mdfiles[@]}")"; then
    ok "skill markdown: ${#mdfiles[@]} files, every table has a separator and even rows, no Spanish prose outside quotes"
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
fi
