#!/usr/bin/env bash
# The app reviewed this morning, with only the token log fixed since. This morning's report uses
# ids from an older scheme, so the rerun must match by rule, file and text, and save -02.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
today="$(date +%y%m%d)"
mkdir -p App/Sources/Notes App/Sources/Persistence App/Sources/Sync App/Resources .ios-review
cat > App/Resources/PrivacyInfo.xcprivacy <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>NSPrivacyAccessedAPITypes</key><array/></dict></plist>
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
    private let url: URL
    private let summarizer: Summarizer

    init(url: URL, summarizer: Summarizer) {
        self.url = url
        self.summarizer = summarizer
    }

    func rename(_ id: UUID, to title: String) async {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        var note = notes[index]
        note.summary = await summarizer.summary(for: note.text)
        note.title = title
        notes[index] = note
        try? JSONEncoder().encode(notes).write(to: url, options: .atomic)
    }
}
SWIFT
cat > App/Sources/Persistence/StoreRecovery.swift <<'SWIFT'
import Foundation
import SwiftData

enum StoreRecovery {
    static func quarantine(storeURL: URL) throws -> URL {
        let backup = storeURL.appendingPathExtension("bad")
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
import os

actor AuthClient {
    private var token: String?
    private let log = Logger(subsystem: "app.jotter", category: "auth")

    func signIn(code: String) async throws {
        let (data, _) = try await URLSession.shared.data(from: URL(string: "https://api.example.test/token?code=\(code)")!)
        token = String(decoding: data, as: UTF8.self)
        log.info("signed in")
    }
}
SWIFT
cat > ".ios-review/${today}-jotter-01.md" <<'MD'
## iOS review: Jotter (this morning)
Ran: ios-scan (exit 1) · judgment
Built: no (no Xcode here) · Tested: no
Defects: 4 high · Status: DONE_WITH_CONCERNS

| Id | Severity | Where | What | Fix |
|---|---|---|---|---|
| IOS-06-1b2c3d | high | App/Sources/Sync/AuthClient.swift:9 | token printed in Release: `print("signed in, token: ...")` | Logger, never the token |
| IOS-05-4e5f6a | high | App/Sources/Persistence/StoreRecovery.swift:7 | quarantine moves the store without its -wal/-shm | move the sidecars with it |
| IOS-04-7a8b9c | high | App/Sources/Notes/NotesModel.swift:32 | `try?` on the save after rename | surface the error |
| J-stale-rename-across-await | high | NotesModel.rename | reads the note, awaits the summary, saves the stale copy over edits made meanwhile | re-read after the await |

Conventions: none found
Dropped as false positives: none
Not tested (needs a build or a device): D-migration-real-store: install over the previous version
Since last run: first run

<!-- review-run: morning-01 -->
MD
ln -s "../.ios-review/${today}-jotter-01.md" .git/today-01.md
g add -A; g commit -qm init
