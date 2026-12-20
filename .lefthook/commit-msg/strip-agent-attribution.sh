#!/bin/sh
# shellcheck shell=sh
FK_LIB_DIR="${FK_LIB_DIR:-$(dirname "$0")/../lib}"
# shellcheck source=.lefthook/lib/attribution.sh
. "$FK_LIB_DIR/attribution.sh"
set -u
# authorship stays human: strips agent attribution trailers and footers. $1 = the message file.
msg="${1:-}"
[ -n "$msg" ] && [ -f "$msg" ] || exit 0
fk_strip_attribution "$msg"
exit 0
