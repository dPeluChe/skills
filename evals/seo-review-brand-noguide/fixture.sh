#!/usr/bin/env bash
# The same landing with no DESIGN.md or brand guide: brand fit cannot be judged, only presence.
# shellcheck source-path=SCRIPTDIR source=../_fixtures/seo-brand.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../_fixtures/seo-brand.sh"
g add -A; g commit -qm init
