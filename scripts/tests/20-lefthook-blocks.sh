# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/REPO_DIR/BASE_YML come from 00-helpers.sh via the runner
# ── hook scripts: every one wired in lefthook-base.yml + shellcheck of every .sh ───

missing=""
for f in "$REPO_DIR"/.lefthook/*/*.sh; do
  case "$f" in */lib/*) continue ;; esac
  grep -q "script: $(basename "$f")$" "$BASE_YML" || missing="$missing $(basename "$f")"
done
if [[ -z "$missing" ]]; then
  ok "every .lefthook script is wired in lefthook-base.yml"
else
  nope "scripts not wired in lefthook-base.yml:$missing"
fi

if ! command -v shellcheck >/dev/null 2>&1; then
  nope "shellcheck not installed (brew install shellcheck)"
else
  # one shellcheck per file, 8 at a time; results are reported in file order
  SC_DIR="$TMP/shellcheck"; mkdir -p "$SC_DIR"; sc_n=0
  for b in "$REPO_DIR"/.lefthook/*/*.sh; do printf '%s\0sh\0%s\0' "$sc_n" "$b"; sc_n=$((sc_n + 1)); done > "$SC_DIR/args"
  for s in "$REPO_DIR/bin/flowkit" "$REPO_DIR"/scripts/*.sh "$REPO_DIR"/scripts/lib/*.sh \
           "$REPO_DIR"/scripts/tests/*.sh "$REPO_DIR"/hooks/harness/*.sh; do
    printf '%s\0-\0%s\0' "$sc_n" "$s"; sc_n=$((sc_n + 1))
  done >> "$SC_DIR/args"
  # shellcheck disable=SC2016  # $0..$3 expand in the sh -c child, not here
  ( cd "$REPO_DIR" && xargs -0 -n3 -P8 sh -c \
      'if [ "$2" = - ]; then shellcheck -x "$3"; else shellcheck -x -s "$2" "$3"; fi > "$0/$1.log" 2>&1; echo $? > "$0/$1.rc"' \
      "$SC_DIR" < "$SC_DIR/args" )
  sc_i=0
  while IFS= read -r -d '' sc_idx && IFS= read -r -d '' sc_dialect && IFS= read -r -d '' sc_file; do
    sc_name="${sc_file#"$REPO_DIR"/}"
    [ "$sc_dialect" = - ] || sc_name="$sc_name (hook script, sh dialect)"
    if [ "$(cat "$SC_DIR/$sc_idx.rc" 2>/dev/null)" = 0 ]; then
      ok "shellcheck clean: $sc_name"
    else
      cat "$SC_DIR/$sc_idx.log" 2>/dev/null
      nope "shellcheck FAILED: ${sc_file#"$REPO_DIR"/}"
    fi
    sc_i=$((sc_i + 1))
  done < "$SC_DIR/args"
  [ "$sc_i" -eq "$sc_n" ] || nope "shellcheck: $sc_i results for $sc_n files"
fi
