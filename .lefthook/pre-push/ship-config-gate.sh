#!/bin/sh
# shellcheck shell=sh
FK_LIB_DIR="${FK_LIB_DIR:-$(dirname "$0")/../lib}"
# shellcheck source=.lefthook/lib/common.sh
. "$FK_LIB_DIR/common.sh"
set -u
# args = the pushed files. Blocks BY DESIGN when lint/typecheck fail; a crash
# while reading the config falls through to the warning, never a stray 127.
[ "$#" -eq 0 ] && exit 0
# hooks config is read by lefthook and gitleaks, never by lint or the build
only_md=1
for f in "$@"; do
  case "${f##*/}" in *.md|lefthook.yml|lefthook.yaml|.lefthook.yml|.lefthook.yaml|lefthook-local.yml|lefthook-local.yaml|.gitleaks-baseline.json|.gitleaks.toml) ;;
    *) only_md=0; break ;; esac
done
if [ "$only_md" -eq 1 ]; then
  fk_warn "docs-only push (docs and hooks config) -- lint/typecheck skipped"
  exit 0
fi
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
log="$(mktemp "${TMPDIR:-/tmp}/fk-gate.XXXXXX" 2>/dev/null)" || log=""
trap 'rm -f "$log"' EXIT
trap 'exit 130' INT TERM
for key in lint typecheck; do
  if [ "$key" = lint ]; then cmd="$lint_cmd"; else cmd="$type_cmd"; fi
  if [ -n "$cmd" ]; then
    fk_warn "$key: $cmd"
    # everything streams (tee -a: a stderr redirected to a file is never truncated);
    # the log keeps this key's last 200 lines for the deps check; rc rides fd 3
    krc="$( { { ( cd "$root" && eval "$cmd" ) 2>&1 3>&-; echo "$?" >&3; } \
      | tee -a /dev/stderr | tail -n 200 > "${log:-/dev/null}"; } 3>&1 )"
    if [ "$krc" != 0 ]; then
      rc=1
      [ "$deps" -eq 0 ] && fk_deps_hint "$root" "$krc" "${log:-/dev/null}" "push again" && deps=1
    fi
  else
    fk_warn "preship config has no $key: key -- $key skipped"
  fi
done
[ "$rc" -ne 0 ] && fk_warn "pre-push FAILED -- fix and push again (never skip the hooks)"
exit "$rc"
