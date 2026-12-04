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
  for f in "$REPO_DIR"/.lefthook/*/*.sh "$REPO_DIR/bin/flowkit" "$REPO_DIR"/scripts/*.sh \
           "$REPO_DIR"/scripts/lib/*.sh "$REPO_DIR"/scripts/tests/*.sh "$REPO_DIR"/hooks/harness/*.sh; do
    printf '%s\0%s\0' "$sc_n" "$f"; sc_n=$((sc_n + 1))
  done > "$SC_DIR/list"
  # shellcheck disable=SC2016  # $0/$1/$i expand in the sh -c child, not here
  ( cd "$REPO_DIR" && xargs -0 -n2 -P8 sh -c \
      'i=$1; shift; case "$1" in */.lefthook/*) set -- -s sh "$1" ;; esac
       shellcheck -x "$@" > "$0/$i.log" 2>&1; echo $? > "$0/$i.rc"' "$SC_DIR" < "$SC_DIR/list" )
  while IFS= read -r -d '' sc_i && IFS= read -r -d '' f; do
    sc_name="${f#"$REPO_DIR"/}"
    case "$f" in */.lefthook/*) sc_name="$sc_name (hook script, sh dialect)" ;; esac
    if [ "$(cat "$SC_DIR/$sc_i.rc" 2>/dev/null)" = 0 ]; then
      ok "shellcheck clean: $sc_name"
    else
      cat "$SC_DIR/$sc_i.log" 2>/dev/null
      nope "shellcheck FAILED: ${f#"$REPO_DIR"/}"
    fi
  done < "$SC_DIR/list"
fi
