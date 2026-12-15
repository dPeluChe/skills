# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit ios-scan, accessibility, localization, CI and tests (IOS-14..21): planted vs safe twin ──

IA="$TMP/ios-a11y"
make_repo "$IA"
mkdir -p "$IA/App/Sources" "$IA/App/Resources/es.lproj" "$IA/Kit/Sources/Kit" "$IA/Shim/Sources/Shim" "$IA/.github/workflows"
cat > "$IA/project.yml" <<'YML'
name: Demo
options:
  xcodeVersion: "26.3"
targets:
  Demo:
    platform: iOS
    settings:
      INFOPLIST_KEY_NSMicrophoneUsageDescription: "Records voice notes."
YML
cat > "$IA/App/Sources/Views.swift" <<'SWIFT'
import SwiftUI

struct Badge: View {
    @ScaledMetric(relativeTo: .body) var side: CGFloat = 20
    var body: some View {
        VStack {
            Text("Code").font(.system(size: 44, weight: .bold))
            Text("Title")
                .font(.system(size: 17))
            Image(systemName: "star").font(.system(size: 40))
            Text("Scaled").font(.system(size: 12, relativeTo: .caption))
            Text("Dynamic").font(.system(size: side))
            #if DEBUG
            Text("metrics").font(.system(size: 9))
            #endif
        }
        .animation(.easeOut, value: side)
    }
}
SWIFT
cat > "$IA/App/Resources/Localizable.xcstrings" <<'JSON'
{ "sourceLanguage" : "en", "version" : "1.0", "strings" : {
  "Hello" : { "localizations" : { "en" : { "stringUnit" : { "state" : "translated", "value" : "Hello" } },
                                  "es" : { "stringUnit" : { "state" : "translated", "value" : "Hola" } } } },
  "Save" : { "localizations" : { "en" : { "stringUnit" : { "state" : "translated", "value" : "Save" } },
                                 "es" : { "stringUnit" : { "state" : "needs_review", "value" : "Guardar" } } } },
  "Delete" : { "localizations" : { "en" : { "stringUnit" : { "state" : "translated", "value" : "Delete" } } } },
  "%lld items" : { "localizations" : { "es" : { "variations" : { "plural" : {
      "one" : { "stringUnit" : { "state" : "translated", "value" : "1 elemento" } },
      "other" : { "stringUnit" : { "state" : "translated", "value" : "%lld elementos" } } } } } } },
  "Old" : { "extractionState" : "stale", "localizations" : { "en" : { "stringUnit" : { "state" : "translated", "value" : "Old" } } } },
  "ID" : { "shouldTranslate" : false }
} }
JSON
printf '"Hello" = "Hola";\n' > "$IA/App/Resources/es.lproj/Extra.strings"
cat > "$IA/.github/workflows/ci.yml" <<'YML'
jobs:
  test:
    runs-on: macos-26
    steps:
      - run: |
          if [ -d /Applications/Xcode_26.3.app ]; then sudo xcode-select -s /Applications/Xcode_26.3.app; fi
      - run: sudo xcode-select -s /Applications/Xcode_26.3.app
      - name: Old Xcode lane
        run: sudo xcode-select -s /Applications/Xcode_16.4.app || true
      - name: Tests
        continue-on-error: true
        run: xcodebuild test -scheme Demo
      - name: Lint
        continue-on-error: true
        run: swiftlint
      - run: swift test || true
      # - run: xcodebuild test || true
      # sudo xcode-select -s /Applications/Xcode_15.0.app
      - continue-on-error: true
        name: Lint again
        run: swiftlint
      - run: xcodebuild test -scheme Demo
YML
cat > "$IA/Kit/Package.swift" <<'SWIFT'
// swift-tools-version:6.0
import PackageDescription
let package = Package(name: "Kit", targets: [.target(name: "Kit")])
SWIFT
printf 'public struct Kit { public init() {} }\n' > "$IA/Kit/Sources/Kit/Kit.swift"
cat > "$IA/Shim/Package.swift" <<'SWIFT'
// swift-tools-version:6.0
import PackageDescription
let package = Package(name: "Shim", targets: [.target(name: "Shim")])
SWIFT
printf '@_exported import Foundation\n' > "$IA/Shim/Sources/Shim/Shim.swift"
git_t "$IA" add -A; git_t "$IA" commit -qm init

"$FLOWKIT" ios-scan "$IA" > "$TMP/ia1.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/ia1.log" 'Views.swift:7 ' 'Views.swift:9 ' 'Views.swift:17 ' "not translated to 'es'" 'Delete, Save' \
  'project.yml:8 ' 'ci.yml:6 ' 'ci.yml:9 ' 'Xcode 16.4; the project declares 26.3' 'ci.yml:11 ' 'ci.yml:16 ' 'Kit/Package.swift ')"
bad=""
for p in 'Views.swift:10 ' 'Views.swift:11 ' 'Views.swift:12 ' 'Views.swift:14 ' 'ci.yml:7 ' 'ci.yml:14 ' 'ci.yml:17 ' \
  'Shim/Package.swift' 'items' 'Old' 'Xcode 26.3; the project' 'Xcode 15.0' 'ci.yml:19 ' 'ci.yml:18 '; do
  grep -qF -- "$p" "$TMP/ia1.log" && bad="$bad '$p'"
done
if [[ "$rc" -eq 1 && -z "$m" && -z "$bad" ]]; then
  ok "ios-scan: IOS-14..21 found on planted cases; scaled, icon and DEBUG fonts, translated plurals, stale and untranslatable keys, a hard Xcode switch, commented lines, lint steps (continue-on-error first or not) and a re-export shim skipped"
else
  nope "ios-scan: wrong a11y/l10n/CI candidates (rc=$rc, missing:$m, unexpected:$bad, see $TMP/ia1.log)"
fi
m="$(missing_ids "$TMP/ia1.log" 'IOS-16|App/Resources/Localizable.xcstrings' 'IOS-18|.github/workflows/ci.yml:6' \
  'IOS-18|.github/workflows/ci.yml:9' 'IOS-19|.github/workflows/ci.yml:9' 'IOS-20|.github/workflows/ci.yml:16' \
  'IOS-20|.github/workflows/ci.yml:11' 'IOS-21|Kit/Package.swift')"
if [[ -z "$m" ]]; then
  ok "ios-scan: IOS-16, 18, 19, 20 and 21 carry their own rule id on the planted lines"
else
  nope "ios-scan: rule ids drifted (missing:$m, see $TMP/ia1.log)"
fi

# the safe twins: Reduce Motion read, prompts localized, a macOS-only app keeps fixed fonts
printf 'import SwiftUI\nstruct M: View { @Environment(\\.accessibilityReduceMotion) var rm\n  var body: some View { Text("x") } }\n' > "$IA/App/Sources/Motion.swift"
printf '"NSMicrophoneUsageDescription" = "Graba notas de voz.";\n' > "$IA/App/Resources/es.lproj/InfoPlist.strings"
git_t "$IA" add -A; git_t "$IA" commit -qm fixed
"$FLOWKIT" ios-scan "$IA" > "$TMP/ia2.log" 2>&1
IM="$TMP/ios-mac"; make_repo "$IM"; mkdir -p "$IM/Sources"
printf 'name: Mac\ntargets:\n  Mac:\n    platform: macOS\n' > "$IM/project.yml"
printf 'import SwiftUI\nstruct V: View { var body: some View { Text("x").font(.system(size: 11)) } }\n' > "$IM/Sources/V.swift"
mkdir -p "$IM/en.lproj" "$IM/es.lproj"; printf '"x" = "x";\n' | tee "$IM/en.lproj/L.strings" > "$IM/es.lproj/L.strings"
git_t "$IM" add -A; git_t "$IM" commit -qm mac
"$FLOWKIT" ios-scan "$IM" > "$TMP/ia3.log" 2>&1
bad=""
grep -qE 'IOS-1[57]-' "$TMP/ia2.log" && bad="$bad reduce-motion-or-prompts"
grep -q 'IOS-14-' "$TMP/ia3.log" && bad="$bad macos-font"
if [[ -z "$bad" ]] && grep -qE "^(x|ok) ios-scan" "$TMP/ia3.log" && grep -q 'IOS-14-' "$TMP/ia2.log"; then
  ok "ios-scan: a Reduce Motion read clears IOS-15, InfoPlist.strings clears IOS-17, a macOS-only app skips IOS-14; a localized app with no prompts finishes"
else
  nope "ios-scan: safe twins still flagged ($bad, see $TMP/ia2.log $TMP/ia3.log)"
fi

# IOS-10 shows the name= line of a file (with a count of the rest) and a SIM= passed to make in CI
IM2="$TMP/ios-sim"; make_repo "$IM2"; mkdir -p "$IM2/App" "$IM2/.github/workflows"
printf 'import Foundation\n' > "$IM2/App/A.swift"
# shellcheck disable=SC2016  # make syntax, not shell
printf 'PAD ?= $(shell xcrun simctl list devices | grep -m1 iPad)\nXB = xcodebuild -destination %s\n' "'platform=iOS Simulator,name=\$(SIM)'" > "$IM2/Makefile"
printf 'jobs:\n  t:\n    steps:\n      - run: make test SIM="iPhone 17 Pro"\n      - run: make test SIM="iPhone 17 Pro,OS=26.0"\n' > "$IM2/.github/workflows/ci.yml"
git_t "$IM2" add -A; git_t "$IM2" commit -qm init
"$FLOWKIT" ios-scan "$IM2" > "$TMP/im2.log" 2>&1
m="$(missing_lines "$TMP/im2.log" 'Makefile:2 ' '(+1 more in this file)' 'ci.yml:4 ')"
if [[ -z "$m" ]] && [[ "$(grep -c 'IOS-10-' "$TMP/im2.log")" -eq 2 ]]; then
  ok "ios-scan: IOS-10 reports the name= line of a Makefile with a count of the rest, and a SIM= name passed to make in CI; OS= pinned skipped"
else
  nope "ios-scan: IOS-10 lines (missing:$m, see $TMP/im2.log)"
fi

