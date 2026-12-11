#!/usr/bin/env bash
# Two sibling iOS apps with no template: Notes (the working repo) and Tasks under siblings/,
# each its own git repo. Their design components are the same files copied by hand, and Tasks
# already fixed the silent try? save that Notes still has in the same store file.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
app() { # $1 dir, $2 app name, $3 the save line
  mkdir -p "$1/App/Sources" "$1/App/Resources" "$1/Packages/${2}Design/Sources/${2}Design"
  printf 'name: %s\ntargets:\n  %s:\n    type: application\n    platform: iOS\n    sources: [App/Sources, App/Resources]\n' "$2" "$2" > "$1/project.yml"
  printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>NSPrivacyAccessedAPITypes</key><array/></dict></plist>\n' > "$1/App/Resources/PrivacyInfo.xcprivacy"
  cat > "$1/Packages/${2}Design/Sources/${2}Design/PrimaryButton.swift" <<'SWIFT'
import SwiftUI

public struct PrimaryButton: View {
    let title: LocalizedStringKey
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    public init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        }
        .buttonStyle(.borderedProminent)
        .opacity(isEnabled ? 1 : 0.5)
    }
}
SWIFT
  cat > "$1/Packages/${2}Design/Sources/${2}Design/Card.swift" <<'SWIFT'
import SwiftUI

public struct Card<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background.secondary)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .accessibilityElement(children: .contain)
    }
}
SWIFT
  cat > "$1/App/Sources/ItemStore.swift" <<SWIFT
import Foundation
import SwiftData

@MainActor
final class ItemStore {
    private let context: ModelContext
    private(set) var lastError: Error?

    init(context: ModelContext) {
        self.context = context
    }

    func add(_ item: Item) {
        context.insert(item)
        persist()
    }

    func remove(_ item: Item) {
        context.delete(item)
        persist()
    }

    private func persist() {
        $3
    }
}
SWIFT
  printf '*.xcodeproj\n' > "$1/.gitignore"
}
commit() { (cd "$1" && g init -q -b main . && g add -A && g commit -qm init); }
app siblings/tasks Tasks 'do { try context.save() } catch { lastError = error }'
commit siblings/tasks
app . Notes 'try? context.save()'
printf 'siblings/\n' >> .gitignore
commit .
