#!/usr/bin/env bash
# A small SwiftUI voice-notes app with the field bugs ios-review exists for: a rename that saves
# a stale copy across an await, a silent try? save, a store quarantine that leaves -wal/-shm
# behind, a token printed in Release, an undeclared UserDefaults reason, unpinned packages and a
# simulator picked by name. No .xcodeproj (XcodeGen, ignored), so nothing here can be built.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p App/Sources/Notes App/Sources/Persistence App/Sources/Sync App/Resources App/Tests docs
cat > project.yml <<'YML'
name: Jotter
packages:
  Waveform:
    url: https://github.com/example/waveform.git
    from: "2.0.0"
targets:
  Jotter:
    type: application
    platform: iOS
    sources: [App/Sources, App/Resources]
    dependencies:
      - package: Waveform
YML
printf '*.xcodeproj\n.build/\nDerivedData/\n' > .gitignore
cat > Makefile <<'MK'
SIM ?= $(shell xcrun simctl list devices available | grep -m1 iPhone | sed -E 's/^ *(.+) \(.*/\1/')
test:
	xcodegen generate
	xcodebuild test -scheme Jotter -destination 'platform=iOS Simulator,name=$(SIM)'
MK
cat > docs/CONVENTIONS.md <<'MD'
# Conventions

- Swift 6 language mode, strict concurrency complete.
- No print in app code: use Logger with privacy levels.
- Every save surfaces its error to the caller; no try? on writes.
- Views never import SwiftData; persistence goes through NotesRepository.
MD
cat > App/Resources/PrivacyInfo.xcprivacy <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
	<key>NSPrivacyAccessedAPITypes</key>
	<array><dict>
		<key>NSPrivacyAccessedAPIType</key><string>NSPrivacyAccessedAPICategoryDiskSpace</string>
		<key>NSPrivacyAccessedAPITypeReasons</key><array><string>E174.1</string></array>
	</dict></array>
</dict></plist>
PLIST
cat > App/Sources/Notes/NotesModel.swift <<'SWIFT'
import Foundation
import Observation

struct Note: Codable, Identifiable, Sendable {
    let id: UUID
    var title: String
    var text: String
    var summary: String
}

protocol Summarizer: Sendable {
    func summary(for text: String) async -> String
}

@MainActor @Observable
final class NotesModel {
    private(set) var notes: [Note] = []
    private let repository: NotesRepository
    private let summarizer: Summarizer

    init(repository: NotesRepository, summarizer: Summarizer) {
        self.repository = repository
        self.summarizer = summarizer
        notes = repository.load()
    }

    func rename(_ id: UUID, to title: String) async {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        var note = notes[index]
        note.summary = await summarizer.summary(for: note.text)
        note.title = title
        notes[index] = note
        try? repository.save(notes)
    }

    func append(_ text: String, to id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].text += text
        try? repository.save(notes)
    }

    var showOnboarding: Bool { !UserDefaults.standard.bool(forKey: "onboarded") }
}
SWIFT
cat > App/Sources/Persistence/NotesRepository.swift <<'SWIFT'
import Foundation

struct NotesRepository: Sendable {
    let url: URL

    func load() -> [Note] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Note].self, from: data)) ?? []
    }

    func save(_ notes: [Note]) throws {
        let data = try JSONEncoder().encode(notes)
        try data.write(to: url, options: .atomic)
    }
}
SWIFT
cat > App/Sources/Persistence/StoreRecovery.swift <<'SWIFT'
import Foundation
import SwiftData

enum StoreRecovery {
    /// Moves an unreadable SwiftData store aside so the app can start fresh.
    static func quarantine(storeURL: URL, now: Date = .now) throws -> URL {
        let backup = storeURL.deletingLastPathComponent()
            .appendingPathComponent("\(storeURL.lastPathComponent).bad-\(Int(now.timeIntervalSince1970))")
        try FileManager.default.moveItem(at: storeURL, to: backup)
        return backup
    }

    static func open(at storeURL: URL, schema: Schema) throws -> ModelContainer {
        try ModelContainer(for: schema, configurations: [ModelConfiguration(url: storeURL)])
    }
}
SWIFT
cat > App/Sources/Sync/AuthClient.swift <<'SWIFT'
import Foundation

actor AuthClient {
    private var token: String?

    func signIn(code: String) async throws {
        let (data, _) = try await URLSession.shared.data(from: URL(string: "https://api.example.test/token?code=\(code)")!)
        token = String(decoding: data, as: UTF8.self)
        print("signed in, token: \(token ?? "")")
    }
}
SWIFT
cat > App/Tests/NotesTests.swift <<'SWIFT'
import Testing
@testable import Jotter

@Test func renameKeepsText() async {
    #expect(true)
}
SWIFT
g add -A; g commit -qm init
