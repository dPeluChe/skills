#!/usr/bin/env bash
# The test tools at the same versions on both CI systems: `brew install` takes the newest, and a
# newer shellcheck once failed a commit that had passed (docs/TASK_COMPLETED/2612.md).
# Usage: bash scripts/ci-tools.sh <bin dir>   (Linux x86_64 or macOS arm64, from the releases)
set -euo pipefail
SHELLCHECK_VERSION=0.11.0
GITLEAKS_VERSION=8.30.1
LEFTHOOK_VERSION=2.1.12
bin="${1:?usage: ci-tools.sh <bin dir>}"
# a new version needs its two sums: `shasum -a 256 <file>`, against the checksums of its release
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) sc=linux.x86_64; gl=linux_x64; lh=Linux_x86_64
    sc_sum=b7af85e41cc99489dcc21d66c6d5f3685138f06d34651e6d34b42ec6d54fe6f6
    gl_sum=551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb
    lh_sum=dad908593c859d139b886c14913a44401d95288aa7642d9bdf6f3bd36bd788ff ;;
  Darwin-arm64) sc=darwin.aarch64; gl=darwin_arm64; lh=MacOS_arm64
    sc_sum=339b930feb1ea764467013cc1f72d09cd6b869ebf1013296ba9055ab2ffbd26f
    gl_sum=b40ab0ae55c505963e365f271a8d3846efbc170aa17f2607f13df610a9aeb6a5
    lh_sum=f23eac328ca50c7b775dc24dc275cdeacb65e16cf8bd1745d18e3c563f704f94 ;;
  *) echo "ci-tools: no pinned build for $(uname -sm)" >&2; exit 1 ;;
esac
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
get() { # $1 release path, $2 sha256, $3 file
  curl -sSfL --retry 3 -o "$tmp/$3" "https://github.com/$1"
  echo "$2  $tmp/$3" | shasum -a 256 -c - >/dev/null || { echo "ci-tools: $1 is not the file that was pinned" >&2; exit 1; }
}
mkdir -p "$bin"
get "koalaman/shellcheck/releases/download/v$SHELLCHECK_VERSION/shellcheck-v$SHELLCHECK_VERSION.$sc.tar.gz" "$sc_sum" sc.tgz
get "gitleaks/gitleaks/releases/download/v$GITLEAKS_VERSION/gitleaks_${GITLEAKS_VERSION}_$gl.tar.gz" "$gl_sum" gl.tgz
get "evilmartians/lefthook/releases/download/v$LEFTHOOK_VERSION/lefthook_${LEFTHOOK_VERSION}_$lh.gz" "$lh_sum" lh.gz
tar -xzOf "$tmp/sc.tgz" "shellcheck-v$SHELLCHECK_VERSION/shellcheck" > "$bin/shellcheck"
tar -xzOf "$tmp/gl.tgz" gitleaks > "$bin/gitleaks"
gunzip -c "$tmp/lh.gz" > "$bin/lefthook"
chmod +x "$bin"/shellcheck "$bin"/gitleaks "$bin"/lefthook
if [[ -n "${GITHUB_PATH:-}" ]]; then echo "$bin" >> "$GITHUB_PATH"; fi
