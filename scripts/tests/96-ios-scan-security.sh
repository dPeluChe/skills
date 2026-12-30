# shellcheck shell=bash
# shellcheck disable=SC2154  # TMP/FLOWKIT come from 00-helpers.sh via the runner
# ── flowkit ios-scan: credentials, ATS and test doubles (IOS-29), the privacy manifest of each
#    extension (IOS-07) and the render path of a view (IOS-12), planted vs safe twin ──

IK="$TMP/ios-creds"; make_repo "$IK"; mkdir -p "$IK/App/Sources" "$IK/App/Tests"
cat > "$IK/App/Sources/Creds.swift" <<'SWIFT'
import SwiftUI
struct Login { // hits
    @AppStorage("authToken") var authToken = ""
    @AppStorage(Keys.openAIAPIKey, store: .shared) var apiKey: String = ""
    func keep(_ t: String, user: User, defaults: UserDefaults) {
        UserDefaults.standard.set(t, forKey: "refresh_token")
        UserDefaults(suiteName: "group.app")?.set(t, forKey: "apiKey.\(user.id)")
        defaults.set(user.password, forKey: Keys.lastLogin)
        UserDefaults.standard.set(
            t,
            forKey: "clientSecret")
        defaults.setValue(t, forKey: Self.accessTokenKey)
    }
}
struct Safe { // near misses
    @AppStorage("maxTokens") var maxTokens = 1500
    @AppStorage("showPassword") var showPassword = false
    @AppStorage("password.options") var options = Data()
    @AppStorage("token") var usesToken: Bool = Env.on
    func keep(_ t: String, on: Bool, defaults: UserDefaults, chain: KeychainSwift) {
        defaults.set(on, forKey: "hasAPIKey")
        defaults.set(t, forKey: "deviceToken")
        defaults.set(FileManager.default.ubiquityIdentityToken, forKey: "ubiquityIdentityToken")
        defaults.set(t, forKey: "contextTokenLimit")
        defaults.set(sealedToken, forKey: "token")
        chain.set(t, forKey: "authToken")
        defaults.removeObject(forKey: "authToken")
        let old = defaults.string(forKey: "authToken")
        // defaults.set(t, forKey: "authToken")
        #if DEBUG
        defaults.set(t, forKey: "authToken")
        #endif
    }
}
SWIFT
cat > "$IK/App/Sources/Session.swift" <<'SWIFT'
import Foundation
struct Session: Codable { let accessToken: String }
func keep(_ s: Session) throws {
    UserDefaults.standard.set(try JSONEncoder().encode(s), forKey: "session")
    UserDefaults.standard.set(Date(), forKey: "recordingSession")
}
SWIFT
printf 'import Foundation\nfunc keep(_ id: String) { UserDefaults.standard.set(id, forKey: "session") }\n' > "$IK/App/Sources/Timer.swift"
printf 'import Foundation\nfunc seed() { UserDefaults.standard.set("t", forKey: "authToken") }\n' > "$IK/App/Tests/SeedTests.swift"
git_t "$IK" add -A; git_t "$IK" commit -qm init
"$FLOWKIT" ios-scan "$IK" > "$TMP/ik1.log" 2>&1; rc=$?
m="$(missing_ids "$TMP/ik1.log" 'IOS-29|App/Sources/Creds.swift:3' 'IOS-29|App/Sources/Creds.swift:4' 'IOS-29|App/Sources/Creds.swift:6' \
  'IOS-29|App/Sources/Creds.swift:7' 'IOS-29|App/Sources/Creds.swift:8' 'IOS-29|App/Sources/Creds.swift:9' \
  'IOS-29|App/Sources/Creds.swift:12' 'IOS-29|App/Sources/Session.swift:4')"
n="$(grep -c 'IOS-29-' "$TMP/ik1.log")"
if [[ "$rc" -eq 1 && -z "$m" && "$n" -eq 8 ]]; then
  ok "ios-scan: IOS-29 on a credential written to UserDefaults or @AppStorage (key, constant, value, over lines, a session in a file with a token); counts, flags, device and iCloud tokens, a bare session, sealed values, a Keychain wrapper, reads, removals, DEBUG and tests skipped"
else
  nope "ios-scan: IOS-29 credentials (rc=$rc, $n hits instead of 8, missing:$m, see $TMP/ik1.log)"
fi

IQ="$TMP/ios-ats"; make_repo "$IQ"; mkdir -p "$IQ/Open" "$IQ/Local" "$IQ/Domain" "$IQ/Debug" "$IQ/Gen"
printf 'let x = 1\n' > "$IQ/Open/A.swift"
ats() { printf '<dict>\n<key>NSAppTransportSecurity</key>\n<dict>\n%s\n</dict>\n<key>CFBundleName</key><string>A</string>\n</dict>\n' "$2" > "$IQ/$1/Info.plist"; }
all='<key>NSAllowsArbitraryLoads</key>
<true/>'
ats Open "$all"; ats Debug "$all"
ats Local "$all"'<key>NSAllowsLocalNetworking</key><true/>'
ats Domain '<!-- <key>NSAllowsArbitraryLoads</key><true/> --><key>NSAllowsArbitraryLoads</key><false/><key>NSExceptionDomains</key><dict><key>example.com</key><dict><key>NSExceptionAllowsInsecureHTTPLoads</key><true/></dict></dict>'
cat > "$IQ/Gen/project.yml" <<'YML'
name: Gen
targets:
  Wide:
    info:
      properties:
        NSAppTransportSecurity:
          # NSAllowsArbitraryLoads: true
          NSAllowsArbitraryLoads: true
        CFBundleName: Wide
  Narrow:
    info:
      properties:
        NSAppTransportSecurity:
          NSAllowsArbitraryLoads: true
          NSAllowsLocalNetworking: true
  Inline:
    info:
      properties:
        NSAppTransportSecurity: { NSAllowsArbitraryLoads: YES }
YML
git_t "$IQ" add -A; git_t "$IQ" commit -qm init
"$FLOWKIT" ios-scan "$IQ" > "$TMP/iq1.log" 2>&1
m="$(missing_ids "$TMP/iq1.log" 'IOS-29|Open/Info.plist:4' 'IOS-29|Gen/project.yml:8' 'IOS-29|Gen/project.yml:19')"
n="$(grep -c 'IOS-29-' "$TMP/iq1.log")"
if [[ -z "$m" && "$n" -eq 3 ]]; then
  ok "ios-scan: IOS-29 on NSAllowsArbitraryLoads true in a plist and project.yml (block or inline); local networking beside it, a per-domain exception, false, comments and a Debug plist skipped"
else
  nope "ios-scan: IOS-29 ATS ($n hits instead of 3, missing:$m, see $TMP/iq1.log)"
fi

IV="$TMP/ios-doubles"; make_repo "$IV"; mkdir -p "$IV/App/Sources/Mocks" "$IV/App/Tests" "$IV/App/Sources/Previews"
printf 'final class MockFeed: Feed { func load() {} }\nstruct FakeGlassView: View { var body: some View { Text("x") } }\n' > "$IV/App/Sources/Mocks/MockFeed.swift"
printf 'public final class StubClient: Client { }\n#if DEBUG\nfinal class MockStore: Store { }\n#endif\n' > "$IV/App/Sources/Client.swift"
cat > "$IV/App/Sources/Env.swift" <<'SWIFT'
import SwiftUI
enum Env {
    static func make(_ backend: String) -> Feed {
        backend == "mock" ? MockFeed() : LiveFeed()
    }
    #if DEBUG
    static func debug() -> Feed { MockFeed() }
    static func store() -> Store { MockStore() }
    #endif
}
struct Card: View { var body: some View { FakeGlassView() } }
SWIFT
printf '#Preview {\n    FeedView(feed: MockFeed())\n}\nstruct FeedPreviews: PreviewProvider {\n    static var previews: some View { FeedView(feed: MockFeed()) }\n}\n' > "$IV/App/Sources/Feed.swift"
printf 'struct RowPreview { let feed = MockFeed() }\n' > "$IV/App/Sources/Previews/Row.swift"
printf 'final class FeedTests { let feed = MockFeed(); let c = StubClient() }\n' > "$IV/App/Tests/FeedTests.swift"
git_t "$IV" add -A; git_t "$IV" commit -qm init
"$FLOWKIT" ios-scan "$IV" > "$TMP/iv1.log" 2>&1
m="$(missing_ids "$TMP/iv1.log" 'IOS-29|App/Sources/Env.swift:4')"; n="$(grep -c 'IOS-29-' "$TMP/iv1.log")"
if [[ -z "$m" && "$n" -eq 1 ]]; then
  ok "ios-scan: IOS-29 on a mock that Release code constructs, its type under Mocks/; #if DEBUG, previews, tests, a stub only tests build and a Fake view skipped"
else
  nope "ios-scan: IOS-29 test doubles ($n hits instead of 1, missing:$m, see $TMP/iv1.log)"
fi

manifest() { # $1 file, then the API categories it declares
  local f="$1" c; shift; mkdir -p "$(dirname "$f")"
  { printf '<dict><key>NSPrivacyAccessedAPITypes</key><array>\n'
    for c in "$@"; do printf '<dict><key>NSPrivacyAccessedAPIType</key><string>NSPrivacyAccessedAPICategory%s</string></dict>\n' "$c"; done
    printf '</array></dict>\n'; } > "$f"
}
IX2="$TMP/ios-ext"; make_repo "$IX2"
mkdir -p "$IX2/App/Sources" "$IX2/Tunnel" "$IX2/Widget" "$IX2/Upload" "$IX2/Finder" "$IX2/Shared" "$IX2/Kit/Sources/Kit"
cat > "$IX2/project.yml" <<'YML'
name: Demo
targets:
  Demo:
    type: application
    platform: iOS
    sources: [App, Shared]
    dependencies:
      - package: Kit
  Tunnel:
    type: app-extension
    platform: iOS
    sources:
      - path: Tunnel
        excludes:
          - "Unused.swift"
      - path: Shared
    dependencies:
      - package: Kit
  Widget:
    type: app-extension
    platform: iOS
    sources: [Widget]
    dependencies:
      - package: KitRepo
        product: Kit
  Upload:
    type: extensionkit-extension
    platform: iOS
    sources:
    - Upload
  Finder:
    type: app-extension
    platform: macOS
    sources: Finder
YML
manifest "$IX2/App/PrivacyInfo.xcprivacy" UserDefaults FileTimestamp SystemBootTime
manifest "$IX2/Upload/PrivacyInfo.xcprivacy" DiskSpace
printf 'let on = UserDefaults.standard.bool(forKey: "on")\n' | tee "$IX2/App/Sources/A.swift" "$IX2/Finder/F.swift" > "$IX2/Tunnel/T.swift"
printf 'let up = ProcessInfo.processInfo.systemUptime\n' > "$IX2/Tunnel/Unused.swift"
printf 'let k: [URLResourceKey] = [.contentModificationDateKey]\n' > "$IX2/Shared/S.swift"
printf '// UserDefaults is read by the app\nlet r = Reader().age\n' > "$IX2/Widget/W.swift"
printf 'let f = URL.homeDirectory.volumeAvailableCapacity\n' > "$IX2/Upload/U.swift"
printf 'public struct Reader { public var age: Double { ProcessInfo.processInfo.systemUptime } }\n' > "$IX2/Kit/Sources/Kit/Reader.swift"
printf 'public struct Settings { let d = UserDefaults.standard }\n' > "$IX2/Kit/Sources/Kit/Settings.swift"
git_t "$IX2" add -A; git_t "$IX2" commit -qm init
"$FLOWKIT" ios-scan "$IX2" > "$TMP/ie1.log" 2>&1
m="$(missing_lines "$TMP/ie1.log" 'in extension Tunnel, which has no PrivacyInfo.xcprivacy (UserDefaults)' 'in extension Tunnel, which has no PrivacyInfo.xcprivacy (FileTimestamp)' \
  'in extension Widget (package Kit), which has no PrivacyInfo.xcprivacy (SystemBootTime)')$(missing_ids "$TMP/ie1.log" 'IOS-07|Tunnel/T.swift:1' 'IOS-07|Shared/S.swift:1' 'IOS-07|Kit/Sources/Kit/Reader.swift:1')"
n="$(grep -c 'IOS-07-' "$TMP/ie1.log")"
manifest "$IX2/Tunnel/PrivacyInfo.xcprivacy" UserDefaults
manifest "$IX2/Widget/PrivacyInfo.xcprivacy" SystemBootTime
printf 'let f = URL.homeDirectory.volumeAvailableCapacity\n' > "$IX2/App/Sources/B.swift"
git_t "$IX2" add -A; git_t "$IX2" commit -qm manifests
"$FLOWKIT" ios-scan "$IX2" > "$TMP/ie2.log" 2>&1
m2="$(missing_lines "$TMP/ie2.log" 'in extension Tunnel, not declared in its own PrivacyInfo.xcprivacy (FileTimestamp)' 'App/Sources/B.swift:1 ' 'not declared in PrivacyInfo.xcprivacy (DiskSpace)')"
n2="$(grep -c 'IOS-07-' "$TMP/ie2.log")"
if [[ -z "$m$m2" && "$n" -eq 3 && "$n2" -eq 2 ]]; then
  ok "ios-scan: IOS-07 holds each extension of project.yml to its own manifest (its files, a shared folder, a package type it uses) and the app to the app's; excluded files, unused package code, comments, a declared extension and a macOS one skipped"
else
  nope "ios-scan: IOS-07 per extension ($n hits instead of 3, then $n2 instead of 2, missing:$m$m2, see $TMP/ie1.log $TMP/ie2.log)"
fi

IJ="$TMP/ios-pbx"; make_repo "$IJ"; mkdir -p "$IJ/ios/App.xcodeproj" "$IJ/ios/App" "$IJ/ios/Share" "$IJ/ios/Live" "$IJ/ios/Finder"
cat > "$IJ/ios/App.xcodeproj/project.pbxproj" <<'PBX'
// !$*UTF8*$!
{
	objects = {
		AA /* App.swift in Sources */ = {isa = PBXBuildFile; fileRef = AB /* App.swift */; };
		SA = {isa = PBXBuildFile; fileRef = SB; };
		SP = {isa = PBXBuildFile; fileRef = SQ; };
		AB = {isa = PBXFileReference; path = App.swift; sourceTree = "<group>"; };
		SB = {isa = PBXFileReference; path = "Share.swift"; sourceTree = "<group>"; };
		SQ = {isa = PBXFileReference; path = PrivacyInfo.xcprivacy; sourceTree = "<group>"; };
		G0 = {isa = PBXGroup; children = (GA, GS, GL, GM, ); sourceTree = "<group>"; };
		GA = {isa = PBXGroup; children = (AB, ); path = App; sourceTree = "<group>"; };
		GS = {isa = PBXGroup; children = (SB, SQ, ); path = Share; sourceTree = "<group>"; };
		GL = {isa = PBXFileSystemSynchronizedRootGroup; exceptions = (XL, ); path = Live; sourceTree = "<group>"; };
		XL = {isa = PBXFileSystemSynchronizedBuildFileExceptionSet; membershipExceptions = (Out.swift, ); target = TL; };
		PA = {isa = PBXSourcesBuildPhase; files = (AA, ); };
		PS = {isa = PBXSourcesBuildPhase; files = (SA, ); };
		PR = {isa = PBXResourcesBuildPhase; files = (SP, ); };
		TA = {isa = PBXNativeTarget; name = App; buildPhases = (PA, ); productType = "com.apple.product-type.application"; };
		TS = {isa = PBXNativeTarget; name = Share; buildPhases = (PS, PR, ); productType = "com.apple.product-type.app-extension"; };
		TM = {isa = PBXNativeTarget; name = Finder; buildConfigurationList = CL; buildPhases = (); fileSystemSynchronizedGroups = (GM, ); productType = "com.apple.product-type.app-extension"; };
		CL = {isa = XCConfigurationList; buildConfigurations = (CD, CR, ); };
		CD = {isa = XCBuildConfiguration; buildSettings = {SDKROOT = macosx; }; name = Debug; };
		CR = {isa = XCBuildConfiguration; buildSettings = {SDKROOT = macosx; }; name = Release; };
		GM = {isa = PBXFileSystemSynchronizedRootGroup; path = Finder; sourceTree = "<group>"; };
		TL = {isa = PBXNativeTarget; name = Live; buildPhases = (); fileSystemSynchronizedGroups = (GL, ); productType = "com.apple.product-type.app-extension"; };
	};
}
PBX
manifest "$IJ/ios/App/PrivacyInfo.xcprivacy" UserDefaults SystemBootTime
manifest "$IJ/ios/Share/PrivacyInfo.xcprivacy" UserDefaults
printf 'let on = UserDefaults.standard.bool(forKey: "on")\n' | tee "$IJ/ios/App/App.swift" "$IJ/ios/Share/Share.swift" "$IJ/ios/Finder/F.swift" > "$IJ/ios/Live/Live.swift"
printf 'let up = ProcessInfo.processInfo.systemUptime\n' > "$IJ/ios/Live/Out.swift"
git_t "$IJ" add -A; git_t "$IJ" commit -qm init
"$FLOWKIT" ios-scan "$IJ" > "$TMP/ij1.log" 2>&1
n="$(grep -c 'IOS-07-' "$TMP/ij1.log")"
if [[ -z "$(missing_ids "$TMP/ij1.log" 'IOS-07|ios/Live/Live.swift:1')" && "$n" -eq 1 ]]; then
  ok "ios-scan: IOS-07 reads extension targets from a .pbxproj, build phases and synchronized folders with their exceptions; a macOS one skipped"
else
  nope "ios-scan: IOS-07 from a .pbxproj ($n hits instead of 1, see $TMP/ij1.log)"
fi
printf '{ objects = { TA = ' > "$IJ/ios/App.xcodeproj/project.pbxproj"; printf 'app-extension\n' >> "$IJ/ios/App.xcodeproj/project.pbxproj"
git_t "$IJ" commit -qam broken; "$FLOWKIT" ios-scan "$IJ" > "$TMP/ij2.log" 2>&1; rc=$?
if [[ "$rc" -eq 2 ]] && grep -q 'not run for rule(s) IOS-07' "$TMP/ij2.log"; then
  ok "ios-scan: a project it cannot read is 'not run' for IOS-07 and exits 2"
else
  nope "ios-scan: an unreadable project passed (rc=$rc, see $TMP/ij2.log)"
fi

IU="$TMP/ios-render"; make_repo "$IU"; mkdir -p "$IU/App"
cat > "$IU/App/Views.swift" <<'SWIFT'
import SwiftUI
struct Photo: View {
    let url: URL
    @State private var data: Data?
    private let once: Data = { Data(contentsOf: seed) }()
    var body: some View {
        VStack {
            Text("}}}")
            if let raw = try? Data(contentsOf: url) { Text("\(raw.count)") }
            if let ui = Self.decoded(url) { Image(uiImage: ui) }
            cover
            Button("Import", action: load)
            Button {
                data = try? Data(contentsOf: url)
            } label: {
                Image(uiImage: UIImage(data: data!)!)
            }
        }
        .task(id: url) {
            data = await Task.detached { try? Data(contentsOf: url) }.value
        }
        .onAppear { load() }
        .fileImporter(isPresented: $on, allowedContentTypes: [.json]) { result in
            data = try? Data(contentsOf: result.get())
        }
    }
    private var cover: Image { Image(uiImage: UIImage(contentsOfFile: url.path)!) }
    private static func decoded(_ u: URL) -> UIImage? {
        UIImage(contentsOfFile: u.path)
    }
    private func load() {
        data = try? Data(contentsOf: url)
    }
}
struct Loader { func read(_ u: URL) -> Data? { try? Data(contentsOf: u) } }
SWIFT
git_t "$IU" add -A; git_t "$IU" commit -qm init
"$FLOWKIT" ios-scan "$IU" > "$TMP/iu1.log" 2>&1
m="$(missing_ids "$TMP/iu1.log" 'IOS-12|App/Views.swift:9' 'IOS-12|App/Views.swift:16' 'IOS-12|App/Views.swift:27' 'IOS-12|App/Views.swift:29')"
n="$(grep -c 'IOS-12-' "$TMP/iu1.log")"
if [[ -z "$m" && "$n" -eq 4 ]]; then
  ok "ios-scan: IOS-12 on a file read in body, a Button label, or a property and helper that body uses; reads in a Task, .task, .onAppear, a Button action, an importer, a stored closure and outside a view skipped, a brace in a string not counted"
else
  nope "ios-scan: IOS-12 render path ($n hits instead of 4, missing:$m, see $TMP/iu1.log)"
fi
