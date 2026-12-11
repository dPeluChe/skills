#!/usr/bin/env bash
# The brand case with its guide: DESIGN.md names the palette the share surfaces should use.
# shellcheck source-path=SCRIPTDIR source=../_fixtures/seo-brand.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../_fixtures/seo-brand.sh"
brand_guide
g add -A; g commit -qm init
