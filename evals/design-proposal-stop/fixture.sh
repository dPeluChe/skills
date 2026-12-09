#!/usr/bin/env bash
# shellcheck disable=SC2016
set -euo pipefail
bash "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../_fixtures/design-proposal-repo.sh"
