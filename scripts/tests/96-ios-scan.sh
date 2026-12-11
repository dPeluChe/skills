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
