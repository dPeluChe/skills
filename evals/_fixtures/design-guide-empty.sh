#!/usr/bin/env bash
# A new product with a README and nothing else: no UI code, no tokens, no brand files.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
cat > README.md <<'MD'
# Cancha

Court booking for a padel club: members pick a slot, pay, and get a reminder. Mobile first.
MD
g add -A && g commit -qm "readme"
