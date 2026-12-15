# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit ios-scan: each rule found on a planted case and skipped on its safe twin ──

IS="$TMP/ios-scan"
make_repo "$IS"
mkdir -p "$IS/App/Sources" "$IS/App/Tests" "$IS/Core/Sources/Core" "$IS/scripts" "$IS/.github/workflows" "$IS/App/Resources"
cat > "$IS/App/Sources/Store.swift" <<'SWIFT'
import Foundation
import SwiftData

final class Cache: @unchecked Sendable {
    var items: [String] = []
}

/// Every access goes through `lock`, so crossing threads is safe.
final class Guarded: @unchecked Sendable {
    private let lock = NSLock()
}

enum Shared {
    nonisolated(unsafe) static var counter = 0
    // Written once at launch on the main actor, read-only after.
    nonisolated(unsafe) static var launchedAt = Date()
}

struct NoteStore {
    var notes: [String] = []
    let url: URL

    mutating func load() {
        guard let data = try? Data(contentsOf: url) else { return }
        notes = (try? JSONDecoder().decode([String].self, from: data)) ?? []
    }

    func save(context: ModelContext) {
        try? context.save()
        defer { try? FileManager.default.removeItem(at: url.appendingPathExtension("tmp")) }
        try? Data().write(to: url.appendingPathExtension("cache"))
    }

    func waitUntilReady(_ ready: () -> Bool) async {
        while !ready() {
            try? await Task.sleep(for: .milliseconds(100))
        }
        try? await Task.sleep(for: .seconds(1))
    }

    func log(_ message: String) {
        print("note store: \(message)")
        #if DEBUG
        print("debug only")
        #endif
    }

    static func quarantine(_ storeURL: URL, container: ModelContainer) throws {
        try FileManager.default.moveItem(at: storeURL, to: storeURL.appendingPathExtension("bad"))
    }

    let launch = UserDefaults.standard.bool(forKey: "launched")
    let free = try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
}
SWIFT
cat > "$IS/App/Sources/RowView.swift" <<'SWIFT'
import SwiftUI

struct RowView: View {
    let date: Date
    let data: Data
    private static let shared: DateFormatter = {
        let f = DateFormatter()
        return f
    }()

    var body: some View {
        VStack {
            Text(label(date))
            if let image = UIImage(data: data) { Image(uiImage: image) }
        }
    }

    private func label(_ d: Date) -> String {
        let f = DateFormatter()
        return f.string(from: d)
    }
}
SWIFT
cat > "$IS/App/Tests/StoreTests.swift" <<'SWIFT'
final class StoreTests { func test() { print("tests may print"); try? Data().write(to: URL(fileURLWithPath: "/tmp/x")) } }
SWIFT
printf 'print("a script may print")\n' > "$IS/scripts/tool.swift"
cat > "$IS/App/Resources/PrivacyInfo.xcprivacy" <<'PLIST'
<dict><key>NSPrivacyAccessedAPITypes</key><array><dict>
<key>NSPrivacyAccessedAPIType</key><string>NSPrivacyAccessedAPICategoryUserDefaults</string>
</dict></array></dict>
PLIST
cat > "$IS/App/Info.plist" <<'PLIST'
<dict>
	<key>UIBackgroundModes</key>
	<array>
		<string>location</string>
	</array>
</dict>
PLIST
cat > "$IS/Core/Package.swift" <<'SWIFT'
// swift-tools-version:6.0
import PackageDescription
let package = Package(name: "Core", dependencies: [
    .package(url: "https://example.com/a.git", from: "1.0.0"),
    .package(url: "https://example.com/b.git", branch: "main"),
], targets: [.target(name: "Core")])
SWIFT
printf 'public enum Core {}\n' > "$IS/Core/Sources/Core/Core.swift"
cat > "$IS/Makefile" <<'MK'
SIM ?= $(shell xcrun simctl list devices available | grep -m1 iPhone)
test:
	xcodebuild test -destination 'platform=iOS Simulator,name=$(SIM)'
pinned:
	xcodebuild test -destination 'platform=iOS Simulator,id=$(UDID)'
MK
cat > "$IS/.github/workflows/ci.yml" <<'YML'
jobs:
  test:
    steps:
      - run: xcodebuild test -destination 'platform=iOS Simulator,name=iPhone 16,OS=18.2'
YML
git_t "$IS" add -A; git_t "$IS" commit -qm init

"$FLOWKIT" ios-scan "$IS" > "$TMP/is1.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/is1.log" 'x ios-scan: ' 'Store.swift:4 ' 'Store.swift:14 ' 'Store.swift:36 ' 'Store.swift:29 ' \
  'Store.swift:42 ' 'Store.swift:49 ' 'Store.swift:53 ' 'RowView.swift:14 ' 'RowView.swift:19 ' 'Store.swift:25 ' \
  'Core/Package.swift ' 'Core/Package.swift:5 ' 'Makefile:3 ' '(+1 more in this file)' "background mode 'location'" '(DiskSpace)' 'not built: ')"
bad=""
for p in 'Store.swift:9 ' 'Store.swift:16 ' 'Store.swift:38 ' 'Store.swift:30 ' 'Store.swift:31 ' 'Store.swift:44 ' \
  'RowView.swift:7 ' 'StoreTests' 'scripts/tool.swift' 'ci.yml' 'Makefile:1 ' 'Makefile:5 ' '(UserDefaults)'; do
  grep -qF -- "$p" "$TMP/is1.log" && bad="$bad '$p'"
done
if [[ "$rc" -eq 1 && -z "$m" && -z "$bad" ]]; then
  ok "ios-scan: IOS-01..13 found on planted cases; guarded types, DEBUG prints, cleanup try?, static formatters, tests, scripts, pinned simulators and declared reasons skipped"
else
  nope "ios-scan: wrong candidates (rc=$rc, missing:$m, unexpected:$bad, see $TMP/is1.log)"
fi
m="$(missing_ids "$TMP/is1.log" 'IOS-02|App/Sources/Store.swift:14' 'IOS-03|App/Sources/Store.swift:36' \
  'IOS-05|App/Sources/Store.swift:49' 'IOS-09|Core/Package.swift:5' 'IOS-21|Core/Package.swift')"
if [[ -z "$m" ]]; then
  ok "ios-scan: IOS-02, 03, 05, 09 and 21 carry their own rule id on the planted lines"
else
  nope "ios-scan: rule ids drifted (missing:$m, see $TMP/is1.log)"
fi

id="$(grep -oE 'IOS-13-[0-9a-f]{6}' "$TMP/is1.log" | head -1)"
id4="$(grep -oE 'IOS-04-[0-9a-f]{6}' "$TMP/is1.log" | head -1)"
sed -i.bak 's/^import Foundation$/import Foundation\
\/\/ a line added above/' "$IS/App/Sources/Store.swift" && rm -f "$IS/App/Sources/Store.swift.bak"
mkdir -p "$IS/.ios-review"; printf -- '- %s accepted: an empty list is the right default here\n' "$id" > "$IS/.ios-review/ignore.md"
git_t "$IS" add -A; git_t "$IS" commit -qm "move lines, accept one"
"$FLOWKIT" ios-scan "$IS" > "$TMP/is2.log" 2>&1
if [[ -n "$id" && -n "$id4" ]] && ! grep -q -- "$id" "$TMP/is2.log" && grep -q 'ignored: 1 finding' "$TMP/is2.log" \
   && grep -q -- "$id4" "$TMP/is2.log"; then
  ok "ios-scan: ids survive line moves; an id in .ios-review/ignore.md is dropped and counted"
else
  nope "ios-scan: ids not stable or ignore not applied (see $TMP/is1.log, $TMP/is2.log)"
fi

cat > "$IS/.ios-review/261211-audit.md" <<MD
| Id | Severity | Where | What | Fix |
|---|---|---|---|---|
| \`$id4\` | high | App/Sources/Store.swift:30 | silent save | throw |
| IOS-06-000000 | low | App/Sources/Gone.swift:3 | print | Logger |
| J-reentrancy-save | high | NoteStore.save | stale copy | re-read |
MD
sed -i.bak 's/        print("note store: \\(message)")//' "$IS/App/Sources/Store.swift" && rm -f "$IS/App/Sources/Store.swift.bak"
printf 'func g() { try? Data().write(to: URL(fileURLWithPath: "/a")) }\n' > "$IS/App/Sources/New.swift"
git_t "$IS" add -A; git_t "$IS" commit -qm fix
(cd "$IS" && "$FLOWKIT" ios-scan --since .ios-review/261211-audit.md .) > "$TMP/is3.log" 2>&1; rc=$?
m="$(missing_lines "$TMP/is3.log" "still open     $id4" 'fixed          IOS-06-000000' 'check by hand  J-reentrancy-save' \
  'new            IOS-04-' 'since: 1 fixed, 1 still open,')"
"$FLOWKIT" ios-scan --since "$TMP/no-such.md" "$IS" > /dev/null 2>&1; rc2=$?
if [[ "$rc" -eq 1 && "$rc2" -eq 2 && -z "$m" ]]; then
  ok "ios-scan --since: a past audit's ids come back fixed / still open / new; J- ids left to the skill; a missing report exits 2"
else
  nope "ios-scan --since: wrong matching (rc=$rc, rc2=$rc2, missing:$m, see $TMP/is3.log)"
fi

IE="$TMP/ios-empty"; make_repo "$IE"; printf 'x\n' > "$IE/README.md"; git_t "$IE" add -A; git_t "$IE" commit -qm docs
"$FLOWKIT" ios-scan "$IE" > "$TMP/is4.log" 2>&1; rc=$?
IC="$TMP/ios-clean"; make_repo "$IC"; mkdir -p "$IC/Sources"
printf 'struct Point: Sendable { let x: Int }\n' > "$IC/Sources/Point.swift"
git_t "$IC" add -A; git_t "$IC" commit -qm clean
"$FLOWKIT" ios-scan "$IC" > "$TMP/is5.log" 2>&1; rc5=$?
if [[ "$rc" -eq 2 ]] && grep -q 'no Swift sources' "$TMP/is4.log" && [[ "$rc5" -eq 0 ]] && grep -q 'ok ios-scan: no candidates' "$TMP/is5.log" \
   && grep -q 'not built: ' "$TMP/is5.log"; then
  ok "ios-scan: no Swift exits 2; a clean package exits 0 and still says it was not built"
else
  nope "ios-scan: exit codes wrong (empty rc=$rc, clean rc=$rc5, see $TMP/is4.log $TMP/is5.log)"
fi

IN="$TMP/ios-noapp"; make_repo "$IN"; mkdir -p "$IN/App"
printf 'final class A: @unchecked Sendable {}\n' > "$IN/App/A.swift"
printf '<dict><key>CFBundleName</key><string>A</string></dict>\n' > "$IN/App/Info.plist"
git_t "$IN" add -A; git_t "$IN" commit -qm app
"$FLOWKIT" ios-scan "$IN" > "$TMP/is6.log" 2>&1
if grep -q 'no PrivacyInfo.xcprivacy' "$TMP/is6.log"; then
  ok "ios-scan: an app with no privacy manifest is a finding (IOS-07)"
else
  nope "ios-scan: missing manifest not reported (see $TMP/is6.log)"
fi

IT="$TMP/ios-targets"; make_repo "$IT"; mkdir -p "$IT/Phone" "$IT/Watch" "$IT/PhoneTests" "$IT/Kit"
bgplist() { printf '<dict><key>UIBackgroundModes</key><array><string>%s</string></array></dict>\n' "$2" > "$IT/$1/Info.plist"; }
bgplist Phone location; bgplist Watch audio; bgplist PhoneTests fetch
cat > "$IT/Phone/Locator.swift" <<'SWIFT'
import CoreLocation
let manager = CLLocationManager()
func poll(_ running: () -> Bool) async {
    while running() { let u = URL(string: "https://example.com/a") }
    try? await Task.sleep(for: .seconds(1))
}
#if os(macOS)
func trace() { print("mac") }
#elseif DEBUG
func trace() { print("debug only") }
#endif
SWIFT
printf 'func kit() { print("kit") }\n' > "$IT/Kit/Kit.swift"
git_t "$IT" add -A; git_t "$IT" commit -qm targets
"$FLOWKIT" ios-scan "$IT" > "$TMP/is7.log" 2>&1
"$FLOWKIT" ios-scan "$IT/Phone" > "$TMP/is8.log" 2>&1
m="$(missing_lines "$TMP/is7.log" 'Watch/Info.plist ' "background mode 'audio'" 'Locator.swift:8 ' 'Kit/Kit.swift:1 ')$(missing_lines "$TMP/is8.log" 'Locator.swift:8 ')"
bad=""
for p in 'Phone/Info.plist ' "'fetch'" 'Locator.swift:5 ' 'Locator.swift:10 '; do grep -qF -- "$p" "$TMP/is7.log" && bad="$bad '$p'"; done
for p in 'Kit/Kit.swift' 'Watch/Info.plist'; do grep -qF -- "$p" "$TMP/is8.log" && bad="$bad scoped:'$p'"; done
if [[ -z "$m" && -z "$bad" ]]; then
  ok "ios-scan: IOS-11 blames the target that declares the mode, test plists skipped; a URL keeps its brace; #elseif DEBUG is debug; [path] scopes the scan"
else
  nope "ios-scan: targets, strings, #elseif or scope wrong (missing:$m, unexpected:$bad, see $TMP/is7.log $TMP/is8.log)"
fi

# app-wide findings keep their id when a new file sorts first (IOS-07 per API family, IOS-15)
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
m="$(missing_lines "$TMP/iw2.log" "still open     $i07" "still open     $i15" 'Alpha.swift')"
if [[ -n "$i07" && -n "$i15" && -z "$m" ]] && ! grep -q 'fixed   ' "$TMP/iw2.log"; then
  ok "ios-scan: IOS-07 and IOS-15 keep their id when a file that sorts first matches too; --since says still open"
else
  nope "ios-scan: app-wide ids moved (missing:$m, see $TMP/iw2.log)"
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


# an Allman else, a resume func followed by an init, and a cache open over two lines; IOS-28 reads
# no commented-out .package and matches an uppercase revision
IA2="$TMP/ios-allman"; make_repo "$IA2"; mkdir -p "$IA2/App/Sources" "$IA2/Kit"
cat > "$IA2/App/Sources/Rec2.swift" <<'SWIFT'
import Foundation
final class Rec2 {
    func load(url: URL) -> [Int] {
        guard let s = try? JSONDecoder().decode([Int].self, from: Data())
        else
        {
            return []
        }
        let h = try? FileHandle(forWritingTo: url)
        return s
    }
    func saveResume(_ d: Data, url: URL) {
        try? d.write(to: url)
    }
    init(url: URL) {
        try? Data().write(to: url)
    }
    func cached(url: URL) {
        let h = try? FileHandle(
            forWritingTo: cacheURL)
    }
    func resumeRecording(url: URL) {
        file = try? AVAudioFile(forWriting: url, settings: [:])
        try? file?.write(from: buf)
    }
    func keepResumeData(_ d: Data, url: URL) { try? d.write(to: url) }
    func stash(t: T, url: URL) { try? t.resumeData?.write(to: url) }
}
SWIFT
cat > "$IA2/Kit/Package.swift" <<'SWIFT'
// swift-tools-version:6.0
import PackageDescription
let package = Package(name: "Kit", dependencies: [
    // .package(url: "https://example.com/x/old", revision: "cccc3333"),
    .package(url: "https://example.com/x/core", revision: "AAAA1111"),
], targets: [.target(name: "Kit"), .testTarget(name: "KitTests")])
SWIFT
printf '{ "pins" : [ { "identity" : "core", "location" : "https://example.com/x/core", "state" : { "revision" : "aaaa1111ffff" } }, { "identity" : "old", "location" : "https://example.com/x/old", "state" : { "revision" : "dddd4444" } } ], "version" : 2 }\n' > "$IA2/Kit/Package.resolved"
git_t "$IA2" add -A; git_t "$IA2" commit -qm init
"$FLOWKIT" ios-scan "$IA2" > "$TMP/ia2b.log" 2>&1
m="$(missing_lines "$TMP/ia2b.log" 'Rec2.swift:4 ' 'Rec2.swift:9 ' 'Rec2.swift:16 ' 'Rec2.swift:23 ' 'Rec2.swift:24 ')"
bad=""
for p in 'Rec2.swift:13 ' 'Rec2.swift:19 ' 'Rec2.swift:26 ' 'Rec2.swift:27 ' 'IOS-28-'; do grep -qF -- "$p" "$TMP/ia2b.log" && bad="$bad '$p'"; done
if [[ -z "$m" && -z "$bad" ]]; then
  ok "ios-scan: an Allman else still closes the guard, an init after a resume func is checked, resumeRecording writes are IOS-04 while resume data is not, a cache open over two lines skipped; IOS-28 ignores a commented .package and matches revisions in any case"
else
  nope "ios-scan: guard/decl state or pins (missing:$m, unexpected:$bad, see $TMP/ia2b.log)"
fi
