# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit ios-scan: app-wide ids, writes opened over two lines, guard decodes, nested resolved, simulator lines ──

# app-wide findings keep their id when a new file sorts first (IOS-07 per API family, IOS-15, UI-20)
IW="$TMP/ios-appwide"; make_repo "$IW"; mkdir -p "$IW/App/Sources"
printf '<plist><dict><key>UIApplicationSceneManifest</key><dict/></dict></plist>\n' > "$IW/App/Info.plist"
printf '<plist><dict><key>NSPrivacyAccessedAPITypes</key><array/></dict></plist>\n' > "$IW/App/PrivacyInfo.xcprivacy"
printf 'import SwiftUI\nfunc age(_ u: URL) { _ = try? u.resourceValues(forKeys: [.contentModificationDateKey]) }\nfunc go() { withAnimation { } }\n' > "$IW/App/Sources/Zeta.swift"
git_t "$IW" add -A; git_t "$IW" commit -qm init
"$FLOWKIT" ios-scan "$IW" > "$TMP/iw1.log" 2>&1
i07="$(grep -oE 'IOS-07-[0-9a-f]{6}' "$TMP/iw1.log" | head -1)"; i15="$(grep -oE 'IOS-15-[0-9a-f]{6}' "$TMP/iw1.log" | head -1)"
# shellcheck disable=SC2016  # backticks are Markdown, not shell
printf '| id | sev | where |\n|---|---|---|\n| %s | high | `App/Sources/Zeta.swift:2` |\n| %s | low | `App/Sources/Zeta.swift:3` |\n' "$i07" "$i15" > "$TMP/iw-report.md"
cp "$IW/App/Sources/Zeta.swift" "$IW/App/Sources/Alpha.swift"
git_t "$IW" add -A; git_t "$IW" commit -qm alpha
"$FLOWKIT" ios-scan --since "$TMP/iw-report.md" "$IW" > "$TMP/iw2.log" 2>&1
UW="$TMP/ui-appwide"; make_repo "$UW"; mkdir -p "$UW/src"
printf '@keyframes rise { from { opacity: 0 } }\n' > "$UW/src/zeta.css"
git_t "$UW" add -A; git_t "$UW" commit -qm init
"$FLOWKIT" ui-scan "$UW" > "$TMP/uw1.log" 2>&1
cp "$UW/src/zeta.css" "$UW/src/alpha.css"; git_t "$UW" add -A; git_t "$UW" commit -qm alpha
"$FLOWKIT" ui-scan "$UW" > "$TMP/uw2.log" 2>&1
u1="$(grep -oE 'UI-20-[0-9a-f]{6}' "$TMP/uw1.log")"; u2="$(grep -oE 'UI-20-[0-9a-f]{6}' "$TMP/uw2.log")"
m="$(missing_lines "$TMP/iw2.log" "still open     $i07" "still open     $i15" 'Alpha.swift')"
if [[ -n "$i07" && -n "$i15" && -z "$m" && -n "$u1" && "$u1" == "$u2" ]] && ! grep -q 'fixed   ' "$TMP/iw2.log"; then
  ok "ios-scan/ui-scan: IOS-07, IOS-15 and UI-20 keep their id when a file that sorts first matches too; --since says still open"
else
  nope "ios-scan/ui-scan: app-wide ids moved (missing:$m, UI-20 $u1 -> $u2, see $TMP/iw2.log $TMP/uw2.log)"
fi

# IOS-04 on files opened for writing (one line or two), resume data skipped; IOS-13 on a guard decode
IR="$TMP/ios-writes"; make_repo "$IR"; mkdir -p "$IR/App/Sources"
cat > "$IR/App/Sources/Rec.swift" <<'SWIFT'
import AVFoundation
final class Rec {
    var file: AVAudioFile?
    func start(url: URL) {
        file = try? AVAudioFile(
            forWriting: url, settings: [:])
        let h = try? FileHandle(forWritingTo: url)
        let r = try? AVAudioFile(forReading: url)
        guard let g = try? FileHandle(forWritingTo: url) else { return }
        if let k = try? FileHandle(forWritingTo: url) { k.closeFile() }
    }
    func saveResume(_ data: Data, url: URL) {
        try? data.write(to: url, options: .atomic)
    }
    func load(url: URL) -> Snap {
        guard let data = try? Data(contentsOf: url),
            let s = try? JSONDecoder().decode(Snap.self, from: data)
        else { return Snap() }
        return s
    }
    func strict(url: URL) throws -> Snap {
        guard let data = try? Data(contentsOf: url),
            let s = try? JSONDecoder().decode(Snap.self, from: data)
        else { throw E.bad }
        return s
    }
    func list(d: Data) -> [Int] {
        guard let s = try? JSONDecoder().decode([Int].self, from: d) else {
            return []
        }
        return s
    }
}
SWIFT
git_t "$IR" add -A; git_t "$IR" commit -qm init
"$FLOWKIT" ios-scan "$IR" > "$TMP/ir1.log" 2>&1
m="$(missing_lines "$TMP/ir1.log" 'Rec.swift:5 ' 'Rec.swift:7 ' 'Rec.swift:17 ' 'Rec.swift:28 ')"
bad=""
for p in 'Rec.swift:8 ' 'Rec.swift:9 ' 'Rec.swift:10 ' 'Rec.swift:13 ' 'Rec.swift:23 '; do grep -qF -- "$p" "$TMP/ir1.log" && bad="$bad '$p'"; done
if [[ -z "$m" && -z "$bad" ]]; then
  ok "ios-scan: IOS-04 on AVAudioFile/FileHandle opened for writing (also over two lines), IOS-13 on a guard decode that returns empty; reading, guard/if-let opens, resume data and a throwing guard skipped"
else
  nope "ios-scan: write/decode candidates (missing:$m, unexpected:$bad, see $TMP/ir1.log)"
fi

# IOS-08: remote packages through a local package with no project-level resolved; IOS-28 pin drift
IP="$TMP/ios-pins"; make_repo "$IP"; mkdir -p "$IP/App/Sources" "$IP/Packages/Kit/Sources/Kit"
printf '*.xcodeproj\n' > "$IP/.gitignore"
printf 'name: App\npackages:\n  Kit:\n    path: Packages/Kit\ntargets:\n  App:\n    platform: iOS\n' > "$IP/project.yml"
printf 'import Kit\nlet x = 1\n' > "$IP/App/Sources/A.swift"
printf 'public let k = 1\n' > "$IP/Packages/Kit/Sources/Kit/K.swift"
cat > "$IP/Packages/Kit/Package.swift" <<'SWIFT'
// swift-tools-version:6.0
import PackageDescription
let package = Package(name: "Kit",
  dependencies: [
    .package(
        url: "https://example.com/forks/core",
        revision: "aaaa1111")
  ],
  targets: [.target(name: "Kit"), .testTarget(name: "KitTests")])
SWIFT
pin='{ "pins" : [ { "identity" : "core", "location" : "%s", "state" : { "revision" : "%s" } } ], "version" : 2 }\n'
# shellcheck disable=SC2059  # the format is the pin template above
printf "$pin" "https://example.com/upstream/core" "bbbb2222" > "$IP/Packages/Kit/Package.resolved"
git_t "$IP" add -A; git_t "$IP" commit -qm init
"$FLOWKIT" ios-scan "$IP" > "$TMP/ip1.log" 2>&1
mkdir -p "$IP/App.xcworkspace/xcshareddata/swiftpm"
# shellcheck disable=SC2059
printf "$pin" "https://example.com/forks/core" "aaaa1111" | tee "$IP/Packages/Kit/Package.resolved" > "$IP/App.xcworkspace/xcshareddata/swiftpm/Package.resolved"
git_t "$IP" add -A; git_t "$IP" commit -qm pinned
"$FLOWKIT" ios-scan "$IP" > "$TMP/ip2.log" 2>&1
if grep -qE 'IOS-08-[0-9a-f]+ +project\.yml ' "$TMP/ip1.log" && grep -q 'IOS-28-.*Kit/Package.swift:5 ' "$TMP/ip1.log" \
   && ! grep -qE 'IOS-08-[0-9a-f]+ +Packages/' "$TMP/ip1.log" && ! grep -qE 'IOS-(08|28)-' "$TMP/ip2.log"; then
  ok "ios-scan: a local package's own resolved does not pin the app (IOS-08 on project.yml); a resolved pinning another source is IOS-28; a project-level resolved that matches clears both"
else
  nope "ios-scan: nested resolved (see $TMP/ip1.log $TMP/ip2.log)"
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
