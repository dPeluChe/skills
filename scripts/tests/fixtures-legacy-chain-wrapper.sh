#!/bin/sh
# Chain wrapper: a global core.hooksPath disables per-repo hooks, so delegate.
for d in "$(git rev-parse --git-dir)" "$(git rev-parse --git-common-dir)"; do
  h="$d/hooks/@HOOK@"
  if [ -x "$h" ]; then
    "$h" "$@" || exit $?
    break
  fi
done
