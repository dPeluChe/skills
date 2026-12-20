#!/bin/sh
# shellcheck shell=sh
FK_LIB_DIR="${FK_LIB_DIR:-$(dirname "$0")/../lib}"
# shellcheck source=.lefthook/lib/common.sh
. "$FK_LIB_DIR/common.sh"
set -u
# Blocks BY DESIGN when lint/typecheck fail; a crash while reading the config
# falls through to the warning, never a stray 127 (it happened under sh -e).
# The files come from the refs git is pushing (stdin), not from lefthook's {push_files}: that
# list is the checked-out branch's, so pushing another branch skipped the gate.
head="$(git rev-parse --verify --quiet HEAD || true)"
other=""
files="${FK_PUSH_FILES:-}"  # set by flowkit hooks --verify --code
if [ "${1:-}" != --refs ]; then
  [ "$#" -eq 0 ] || files="$(printf '%s\n' "$@")"
elif [ -z "$files" ] && [ ! -t 0 ]; then
  while read -r lref lsha _rref rsha; do
    case "$lsha" in *[!0]*) ;; *) continue ;; esac
    # -m: a merge lists its files too; the range is two or more words on purpose
    # shellcheck disable=SC2046
    new="$(git -c core.quotePath=false log -m --name-only --format= $(fk_push_range "$lsha" "$rsha") --)" \
      || new="?"  # unknown files: run the gate
    [ -n "$new" ] || continue
    files="$files$new
"
    [ "$(git rev-parse "$lsha^{commit}")" = "$head" ] || other="$lref"
  done
fi
[ -n "$files" ] || exit 0
if printf '%s\n' "$files" | { while IFS= read -r f; do
    [ -z "$f" ] || fk_docs_only "$f" || exit 1; done; }; then
  fk_warn "docs-only push (docs and hooks config) -- lint/typecheck skipped"
  exit 0
fi
[ -z "$other" ] || fk_warn "pushing $other, not the checked-out commit: lint/typecheck run on the working tree"
root="$(fk_root)"
lint_cmd=""
type_cmd=""
{
  block="$(fk_config_block "$root")"
  lint_cmd="$(printf '%s\n' "$block" | fk_yaml_get lint)"
  type_cmd="$(printf '%s\n' "$block" | fk_yaml_get typecheck)"
} || true
if [ -z "$lint_cmd" ] && [ -z "$type_cmd" ]; then
  fk_warn "=============================================================="
  fk_warn "no preship config block -- pre-push runs without lint"
  fk_warn "add a '## preship config' block (yaml fence with lint:/typecheck:)"
  fk_warn "to CLAUDE.md -- this push goes through UNCHECKED."
  fk_warn "=============================================================="
  exit 0
fi
set +u  # user commands from the config may expand unset vars
rc=0
deps=0
ran=""
t0="$(date +%s)"
# quiet by default: a clean push prints one line; FLOWKIT_HOOKS_VERBOSE=1 streams every command.
# No temp file: stream, so a failure is never swallowed.
verbose="${FLOWKIT_HOOKS_VERBOSE:-0}"
full="$(mktemp "${TMPDIR:-/tmp}/fk-gate.XXXXXX" 2>/dev/null)" || { full=/dev/null; verbose=1; }
trap '[ "$full" = /dev/null ] || rm -f "$full"' EXIT
trap 'exit 130' INT TERM
if [ "$verbose" = 1 ]; then exec 4>&2; else exec 4>/dev/null; fi
for key in lint typecheck; do
  if [ "$key" = lint ]; then cmd="$lint_cmd"; else cmd="$type_cmd"; fi
  if [ -n "$cmd" ]; then
    [ "$verbose" = 1 ] && fk_warn "$key: $cmd"
    # rc rides fd 3; the output goes to $full and, only when verbose, live to stderr (fd 4)
    krc="$( { { ( cd "$root" && fk_clean_git_env && eval "$cmd" ) 2>&1 3>&- 4>&-; echo "$?" >&3; } \
      | tee "$full" >&4; } 3>&1 )"
    if [ "$krc" != 0 ]; then
      rc=1
      if [ "$verbose" != 1 ]; then fk_warn "$key: $cmd"; cat "$full" >&2; fi
      [ "$deps" -eq 0 ] && fk_deps_hint "$root" "$krc" "$full" "push again" && deps=1
    else
      ran="${ran:+$ran, }$key"
    fi
  else
    fk_warn "preship config has no $key: key -- $key skipped"
  fi
done
if [ "$rc" -ne 0 ]; then
  fk_warn "pre-push FAILED -- fix and push again (never skip the hooks)"
else
  fk_warn "pre-push ok: ${ran:-nothing} in $(( $(date +%s) - t0 ))s (build and tests run in flowkit gate --full, not on push)"
fi
exit "$rc"
