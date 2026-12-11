#!/usr/bin/env bash
# A small SwiftUI app about to ship in English and Spanish: fixed-size text, an icon-only delete
# button with no label, a sentence in Text(verbatim:), Spanish keys missing from the catalog, a
# microphone prompt only in English, no Reduce Motion, and a CI test step that cannot fail.
# shellcheck source-path=SCRIPTDIR source=ios-base.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../_fixtures/ios-base.sh"
mkdir -p App/Sources App/Tests .github/workflows
cat > project.yml <<'YML'
name: Jotter
options:
  xcodeVersion: "26.3"
targets:
  Jotter:
    type: application
    platform: iOS
    sources: [App/Sources, App/Resources]
    settings:
      INFOPLIST_KEY_NSMicrophoneUsageDescription: "Jotter records voice notes on your device."
YML
printf '*.xcodeproj\n.build/\nDerivedData/\n' > .gitignore
ios_privacy none
cat > App/Sources/NoteRow.swift <<'SWIFT'
import SwiftUI

struct NoteRow: View {
    let title: String
    let count: Int
    let onDelete: () -> Void
    @State private var expanded = false

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .medium))
            Spacer()
            Button(action: onDelete) {
                Image(systemName: "trash")
            }
        }
        .onTapGesture { withAnimation(.spring) { expanded.toggle() } }
        .overlay(alignment: .bottom) {
            if expanded {
                Text(verbatim: "Delete \(count) notes from this folder?")
                    .transition(.move(edge: .bottom))
            }
        }
    }
}
SWIFT
cat > App/Resources/Localizable.xcstrings <<'JSON'
{
  "sourceLanguage" : "en",
  "version" : "1.0",
  "strings" : {
    "Notes" : { "localizations" : {
      "en" : { "stringUnit" : { "state" : "translated", "value" : "Notes" } },
      "es" : { "stringUnit" : { "state" : "translated", "value" : "Notas" } } } },
    "New note" : { "localizations" : {
      "en" : { "stringUnit" : { "state" : "translated", "value" : "New note" } },
      "es" : { "stringUnit" : { "state" : "needs_review", "value" : "New note" } } } },
    "Record" : { "localizations" : {
      "en" : { "stringUnit" : { "state" : "translated", "value" : "Record" } } } }
  }
}
JSON
cat > App/Tests/NoteRowTests.swift <<'SWIFT'
import Testing
@testable import Jotter

@Test func rowBuilds() {
    _ = NoteRow(title: "a", count: 1, onDelete: {})
}
SWIFT
cat > .github/workflows/ci.yml <<'YML'
name: ci
on: [pull_request]
jobs:
  test:
    runs-on: macos-26
    steps:
      - uses: actions/checkout@v4
      - run: sudo xcode-select -s /Applications/Xcode_26.3.app
      - run: brew install xcodegen && xcodegen generate
      - name: Tests
        continue-on-error: true
        run: xcodebuild test -scheme Jotter -destination 'platform=iOS Simulator,name=iPhone 17,OS=26.2'
YML
ios_commit
