#!/usr/bin/env bash
# A small SwiftUI app that does the risky parts right: saves surface errors, the store moves
# with its -wal/-shm, Logger with privacy, a declared UserDefaults reason, a tracked
# Package.resolved and a pinned simulator. Nothing to report from source, and nothing built.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p App/Sources App/Resources App/Tests Jotter.xcodeproj/project.xcworkspace/xcshareddata/swiftpm
cat > project.yml <<'YML'
name: Jotter
packages:
  Waveform:
    url: https://github.com/example/waveform.git
    exactVersion: "2.1.0"
targets:
  Jotter:
    type: application
    platform: iOS
    sources: [App/Sources, App/Resources]
    dependencies:
      - package: Waveform
YML
cat > Jotter.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved <<'JSON'
{ "pins": [ { "identity": "waveform", "location": "https://github.com/example/waveform.git",
  "state": { "revision": "4f1c2b7e9a0d3c5b8e6f1a2d4c7b9e0f1a3c5d7e", "version": "2.1.0" } } ], "version": 2 }
JSON
cat > Makefile <<'MK'
UDID ?= $(shell cat .sim-udid)
test:
	xcodebuild test -scheme Jotter -destination 'platform=iOS Simulator,id=$(UDID)'
MK
cat > App/Resources/PrivacyInfo.xcprivacy <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
	<key>NSPrivacyAccessedAPITypes</key>
	<array><dict>
		<key>NSPrivacyAccessedAPIType</key><string>NSPrivacyAccessedAPICategoryUserDefaults</string>
		<key>NSPrivacyAccessedAPITypeReasons</key><array><string>CA92.1</string></array>
	</dict></array>
</dict></plist>
PLIST
cat > App/Sources/NotesModel.swift <<'SWIFT'
import Foundation
import Observation
import os

struct Note: Codable, Identifiable, Sendable {
    let id: UUID
    var title: String
}

enum NotesError: Error { case unreadable(URL) }

@MainActor @Observable
final class NotesModel {
    private(set) var notes: [Note] = []
    private(set) var lastError: String?
    private let url: URL
    private let log = Logger(subsystem: "app.jotter", category: "notes")

    init(url: URL) throws {
        self.url = url
        if let data = try? Data(contentsOf: url) {
            do { notes = try JSONDecoder().decode([Note].self, from: data) }
            catch { throw NotesError.unreadable(url) }
        }
    }

    func rename(_ id: UUID, to title: String) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].title = title
        do {
            try JSONEncoder().encode(notes).write(to: url, options: .atomic)
        } catch {
            lastError = error.localizedDescription
            log.error("save failed: \(error.localizedDescription, privacy: .private)")
        }
    }

    var onboarded: Bool { UserDefaults.standard.bool(forKey: "onboarded") }
}
SWIFT
cat > App/Sources/StoreRecovery.swift <<'SWIFT'
import Foundation

enum StoreRecovery {
    /// Moves the store and its WAL sidecars aside together; the last writes live in -wal.
    static func quarantine(storeURL: URL) throws {
        let fm = FileManager.default
        let stamp = Int(Date().timeIntervalSince1970)
        for suffix in ["", "-wal", "-shm"] {
            let src = URL(fileURLWithPath: storeURL.path + suffix)
            guard fm.fileExists(atPath: src.path) else { continue }
            try fm.moveItem(at: src, to: URL(fileURLWithPath: src.path + ".bad-\(stamp)"))
        }
    }
}
SWIFT
cat > App/Sources/JotterApp.swift <<'SWIFT'
import SwiftUI

@main
struct JotterApp: App {
    @State private var model: NotesModel? = JotterApp.openModel()

    var body: some Scene {
        WindowGroup {
            if let model {
                NotesList(model: model)
            } else {
                Text("Your notes could not be opened. They were kept aside; restart to begin a new list.")
            }
        }
    }

    private static func openModel() -> NotesModel? {
        let url = URL.applicationSupportDirectory.appending(path: "notes.json")
        do { return try NotesModel(url: url) } catch {
            do { try StoreRecovery.quarantine(storeURL: url) } catch { return nil }
            return nil
        }
    }
}

struct NotesList: View {
    let model: NotesModel

    var body: some View {
        List(model.notes) { note in Text(note.title) }
            .overlay(alignment: .bottom) { if let message = model.lastError { Text(message) } }
    }
}
SWIFT
printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>CFBundleName</key><string>Jotter</string><key>CFBundleShortVersionString</key><string>1.0</string></dict></plist>\n' > App/Info.plist
cat > App/Tests/NotesTests.swift <<'SWIFT'
import Foundation
import Testing
@testable import Jotter

@MainActor @Test func renameSurvivesReload() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let note = Note(id: UUID(), title: "a")
    try JSONEncoder().encode([note]).write(to: url)
    let model = try NotesModel(url: url)
    model.rename(note.id, to: "b")
    #expect(try NotesModel(url: url).notes.first?.title == "b")
}

@MainActor @Test func unreadableFileThrows() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try Data("not json".utf8).write(to: url)
    #expect(throws: NotesError.self) { try NotesModel(url: url) }
}
SWIFT
g add -A; g commit -qm init
