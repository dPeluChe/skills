# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit ios-compare: a template and two apps cloned from it, each check on a planted case ──

IX="$TMP/ios-compare"; mkdir -p "$IX"
ixrepo() { # $1 dir, $2 app name: a repo with the shared template pieces
  make_repo "$IX/$1"; mkdir -p "$IX/$1/Sources/Util" "$IX/$1/scripts" "$IX/$1/docs/GUIDES"
  printf 'name: %s\ntargets:\n  %s:\n    platform: iOS\n    settings:\n      SWIFT_TREAT_WARNINGS_AS_ERRORS: YES\n' "$2" "$2" > "$IX/$1/project.yml"
  local i; for i in $(seq 1 16); do printf 'let shared%s = %s\n' "$i" "$i"; done > "$IX/$1/Sources/Util/Shared.swift"
  printf 'let tiny = 1\n' > "$IX/$1/Sources/Util/Tiny.swift"
}
ixstore() { # $1 dir, $2 app name, $3 save line
  { printf 'import SwiftData\nstruct %sStore {\n    let context: ModelContext\n' "$2"
    local i; for i in $(seq 1 8); do printf '    var field%s = %s\n' "$i" "$i"; done
    printf '    func persist() {\n        %s\n    }\n}\n' "$3"; } > "$IX/$1/Sources/${2}Store.swift"
}
ixrepo base Base; ixrepo alpha Alpha; ixrepo beta Beta
cat > "$IX/base/AGENTS.md" <<'MD'
# Rules
- No `@unchecked Sendable`.
- Files stay under 400 lines.
- Swift 6, warnings are errors.
MD
cat > "$IX/base/lefthook.yml" <<'YML'
pre-commit:
  commands:
    fmt:
      run: xcrun swift-format lint --strict {staged_files}
    size:
      run: wc -l {staged_files}
YML
# shellcheck disable=SC2016  # make syntax, not shell
printf 'SIM ?= $(shell xcrun simctl list devices available | grep -m1 iPhone)\ntest:\n\txcodebuild test -destination "platform=iOS Simulator,name=$(SIM)"\n' > "$IX/base/Makefile"
printf '#!/bin/sh\n' > "$IX/base/scripts/afterclone.sh"
printf '# Testing\n' > "$IX/base/docs/GUIDES/TESTING.md"
ixstore base Base 'do { try context.save() } catch { report(error) }'

head -4 "$IX/base/lefthook.yml" > "$IX/alpha/lefthook.yml"
cp "$IX/base/lefthook.yml" "$IX/beta/lefthook.yml"
cp "$IX/base/docs/GUIDES/TESTING.md" "$IX/beta/docs/GUIDES/TESTING.md"
cp "$IX/base/Makefile" "$IX/alpha/Makefile"
# shellcheck disable=SC2016  # make syntax, not shell
printf 'test:\n\txcodebuild test -destination "platform=iOS Simulator,id=$(UDID)"\n' > "$IX/beta/Makefile"
for a in alpha beta; do
  printf 'janitor:\n\tbash scripts/janitor.sh\n' >> "$IX/$a/Makefile"; printf '#!/bin/sh\n' > "$IX/$a/scripts/janitor.sh"
  for i in $(seq 1 16); do printf 'let format%s = "%s"\n' "$i" "$i"; done > "$IX/$a/Sources/Util/Format.swift"
done
printf '# Notes\n' > "$IX/alpha/docs/NOTES.md"
ixstore alpha Alpha 'try? context.save()'
ixstore beta Beta 'do { try context.save() } catch { report(error) }'
for r in base alpha beta; do git_t "$IX/$r" add -A; git_t "$IX/$r" commit -qm init; done

(cd "$IX/base" && "$FLOWKIT" ios-compare --blueprint . ../alpha ../beta) > "$TMP/ix1.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/ix1.log" 'base:AGENTS.md:2 ' 'convention not enforced: unchecked Sendable' '2 enforced' \
  'alpha:lefthook.yml ' 'no hook pre-commit/size' 'alpha:docs/GUIDES/TESTING.md ' 'base:scripts/janitor.sh ' 'make janitor' \
  'base:Makefile ' 'inherited from the blueprint: IOS-10 open here and in alpha' 'alpha:Sources/AlphaStore.swift ' \
  'rule drift: IOS-04 open in alpha, fixed in beta' 'alpha:Sources/Util ' '1 Swift file(s) identical in alpha, beta (not from the blueprint)' \
  'x ios-compare: ')"
bad=""
for p in 'beta:lefthook.yml' 'afterclone' 'NOTES.md' 'Shared.swift' 'Tiny.swift' 'file size limit' 'warnings are errors' \
  'IOS-10 open here and in alpha, beta'; do
  grep -qF -- "$p" "$TMP/ix1.log" && bad="$bad '$p'"
done
if [[ "$rc" -eq 1 && -z "$m" && -z "$bad" ]]; then
  ok "ios-compare: IOS-22..27 found on planted cases; enforced conventions, template-only files, one-app files, template copies, short files and the fixed app skipped"
else
  nope "ios-compare: wrong candidates (rc=$rc, missing:$m, unexpected:$bad, see $TMP/ix1.log)"
fi
m="$(missing_ids "$TMP/ix1.log" 'IOS-22|base:AGENTS.md:2' 'IOS-27|alpha:lefthook.yml' 'IOS-23|base:scripts/janitor.sh' \
  'IOS-23|base:Makefile' 'IOS-24|base:Makefile' 'IOS-26|alpha:Sources/AlphaStore.swift' 'IOS-25|alpha:Sources/Util')"
if [[ -z "$m" ]]; then
  ok "ios-compare: IOS-22..27 each carry their own rule id on the planted case"
else
  nope "ios-compare: rule ids drifted (missing:$m, see $TMP/ix1.log)"
fi

id="$(grep -oE 'IOS-25-[0-9a-f]{6}' "$TMP/ix1.log" | head -1)"
mkdir -p "$IX/base/.ios-review"; printf -- '- %s accepted: generated on purpose\n' "$id" > "$IX/base/.ios-review/ignore.md"
(cd "$IX/base" && "$FLOWKIT" ios-compare --blueprint . ../alpha ../beta) > "$TMP/ix2.log" 2>&1
"$FLOWKIT" ios-compare "$IX/alpha" "$IX/beta" > "$TMP/ix3.log" 2>&1; rc3=$?
"$FLOWKIT" ios-compare "$IX/alpha" > /dev/null 2>&1; rc4=$?
"$FLOWKIT" ios-compare "$IX/alpha" "$TMP/no-such-dir" > /dev/null 2>&1; rc5=$?
bad=""
[[ -n "$id" ]] && grep -q -- "$id" "$TMP/ix2.log" && bad="$bad ignored-id-shown"
grep -q 'ignored: 1 finding' "$TMP/ix2.log" || bad="$bad no-ignore-count"
grep -qE 'IOS-2[2347]-|blueprint' "$TMP/ix3.log" && bad="$bad blueprint-rules-without-blueprint"
grep -q 'identical in alpha, beta' "$TMP/ix3.log" || bad="$bad no-dup-in-workspace"
if [[ -z "$bad" && "$rc3" -eq 1 && "$rc4" -eq 2 && "$rc5" -eq 2 ]]; then
  ok "ios-compare: ignore.md drops an id; WORKSPACE without a blueprint keeps only app-to-app checks; one repo or a non-repo exits 2"
else
  nope "ios-compare: ignore, workspace or exit codes wrong ($bad, rc3=$rc3 rc4=$rc4 rc5=$rc5, see $TMP/ix2.log $TMP/ix3.log)"
fi

mkdir -p "$IX/base/.github/workflows"
printf 'jobs:\n  scan:\n    steps:\n      - run: flowkit ios-scan\n' > "$IX/base/.github/workflows/ci.yml"
# shellcheck disable=SC2016  # markdown, not shell
printf -- '- No `.font(.system(size:))`.\n' >> "$IX/base/AGENTS.md"
git_t "$IX/base" add -A; git_t "$IX/base" commit -qm ci
(cd "$TMP" && "$FLOWKIT" ios-compare --blueprint "$IX/base" "$IX/alpha" "$IX/beta") > "$TMP/ix4.log" 2>&1
if grep -q '4 rule(s) with a known check, 4 enforced' "$TMP/ix4.log" && ! grep -q 'IOS-22-' "$TMP/ix4.log"; then
  ok "ios-compare: a workflow that runs flowkit ios-scan enforces its conventions, run from outside the blueprint"
else
  nope "ios-compare: workflow enforcement missed from another cwd (see $TMP/ix4.log)"
fi
