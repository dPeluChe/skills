#!/usr/bin/env bash
# The test tools at the same versions on both CI systems: `brew install` takes the newest, and a
# newer shellcheck once failed a commit that had passed (docs/TASK_COMPLETED/2612.md).
# Usage: bash scripts/ci-tools.sh <bin dir>   (Linux x86_64 or macOS arm64, from the releases)
set -euo pipefail
SHELLCHECK_VERSION=0.11.0
GITLEAKS_VERSION=8.30.1
LEFTHOOK_VERSION=2.1.12
bin="${1:?usage: ci-tools.sh <bin dir>}"
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) sc=linux.x86_64; gl=linux_x64; lh=Linux_x86_64 ;;
  Darwin-arm64) sc=darwin.aarch64; gl=darwin_arm64; lh=MacOS_arm64 ;;
  *) echo "ci-tools: no pinned build for $(uname -sm)" >&2; exit 1 ;;
esac
get() { curl -sSfL --retry 3 "https://github.com/$1"; }
mkdir -p "$bin"
get "koalaman/shellcheck/releases/download/v$SHELLCHECK_VERSION/shellcheck-v$SHELLCHECK_VERSION.$sc.tar.gz" \
  | tar -xzO "shellcheck-v$SHELLCHECK_VERSION/shellcheck" > "$bin/shellcheck"
get "gitleaks/gitleaks/releases/download/v$GITLEAKS_VERSION/gitleaks_${GITLEAKS_VERSION}_$gl.tar.gz" | tar -xzO gitleaks > "$bin/gitleaks"
get "evilmartians/lefthook/releases/download/v$LEFTHOOK_VERSION/lefthook_${LEFTHOOK_VERSION}_$lh.gz" | gunzip > "$bin/lefthook"
chmod +x "$bin"/shellcheck "$bin"/gitleaks "$bin"/lefthook
