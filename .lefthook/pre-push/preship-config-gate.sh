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
  case "$f" in *.md|lefthook.yml|lefthook-local.yml|.gitleaks-baseline.json) ;;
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
ran=""
t0="$(date +%s)"
log="$(mktemp "${TMPDIR:-/tmp}/fk-gate.XXXXXX" 2>/dev/null)" || log=""
full="$(mktemp "${TMPDIR:-/tmp}/fk-gate-full.XXXXXX" 2>/dev/null)" || full="/dev/null"
trap 'rm -f "$log" "$full"' EXIT
trap 'exit 130' INT TERM
# quiet by default: a clean push prints one line; FLOWKIT_HOOKS_VERBOSE=1 streams every command
verbose="${FLOWKIT_HOOKS_VERBOSE:-0}"
for key in lint typecheck; do
  if [ "$key" = lint ]; then cmd="$lint_cmd"; else cmd="$type_cmd"; fi
  if [ -n "$cmd" ]; then
    [ "$verbose" = 1 ] && fk_warn "$key: $cmd"
    : > "$full"
    # rc rides fd 3; the full output goes to $full (tee, never truncated), to stderr only when verbose
    krc="$( { { ( cd "$root" && fk_clean_git_env && eval "$cmd" ) 2>&1 3>&-; echo "$?" >&3; } \
      | tee "$full" | { if [ "$verbose" = 1 ]; then cat >&2; else cat > /dev/null; fi; }; } 3>&1 )"
    tail -n 200 "$full" > "${log:-/dev/null}"
    if [ "$krc" != 0 ]; then
      rc=1
      if [ "$verbose" != 1 ]; then fk_warn "$key: $cmd"; cat "$full" >&2; fi
      [ "$deps" -eq 0 ] && fk_deps_hint "$root" "$krc" "${log:-/dev/null}" "push again" && deps=1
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
