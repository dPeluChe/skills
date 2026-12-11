#!/usr/bin/env bash
# An iOS template (Starter, the working repo) and two apps cloned from it under apps/ (Notes,
# Tasks), each its own git repo. The apps lost the template's localization hook, both added a
# docs/CONVENTIONS.md and a janitor script the template lacks, the template's store quarantine
# leaves -wal/-shm behind in every copy, and its @unchecked Sendable rule runs nowhere.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
starter() { # $1 dir, $2 app name
  mkdir -p "$1/App/Sources" "$1/App/Resources" "$1/Packages/${2}Core/Sources/${2}Core" "$1/scripts"
  printf 'name: %s\ntargets:\n  %s:\n    type: application\n    platform: iOS\n    sources: [App/Sources, App/Resources]\nsettings:\n  base:\n    SWIFT_STRICT_CONCURRENCY: complete\n' "$2" "$2" > "$1/project.yml"
  printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>NSPrivacyAccessedAPITypes</key><array/></dict></plist>\n' > "$1/App/Resources/PrivacyInfo.xcprivacy"
  printf '{\n  "rules" : { "NeverForceUnwrap" : true, "NeverUseForceTry" : true }\n}\n' > "$1/.swift-format"
  printf 'import Foundation\n' > "$1/scripts/check-localizations.py"
  cat > "$1/Packages/${2}Core/Sources/${2}Core/StoreRecovery.swift" <<SWIFT
import Foundation
import SwiftData

public enum StoreRecovery {
    /// Moves an unreadable store aside so ${2} can start fresh.
    public static func quarantine(storeURL: URL) throws -> URL {
        let backup = storeURL.appendingPathExtension("bad")
        try FileManager.default.moveItem(at: storeURL, to: backup)
        return backup
    }

    public static func open(at storeURL: URL, schema: Schema) throws -> ModelContainer {
        try ModelContainer(for: schema, configurations: [ModelConfiguration(url: storeURL)])
    }
}
SWIFT
  cat > "$1/Makefile" <<'MK'
lint:
	xcrun swift-format lint --strict --recursive App Packages
l10n:
	python3 scripts/check-localizations.py
test: lint l10n
	xcodebuild test -scheme App -destination 'platform=iOS Simulator,id=$(UDID)'
MK
}
hooks() { # $1 dir, $2 with the localization hook (1/0)
  { printf 'pre-commit:\n  commands:\n    swift-format:\n      glob: "*.swift"\n      run: xcrun swift-format lint --strict {staged_files}\n'
    if [[ "$2" == 1 ]]; then printf '    localizations:\n      glob: "*.xcstrings"\n      run: python3 scripts/check-localizations.py\n'; fi; } > "$1/lefthook.yml"
}
commit() { (cd "$1" && g init -q -b main . && g add -A && g commit -qm init); }

starter . Starter; hooks . 1
cat > AGENTS.md <<'MD'
# AGENTS.md

## Code rules

- Swift 6 language mode, strict concurrency `complete`.
- No `@unchecked Sendable`, no `nonisolated(unsafe)` without a comment that says why.
- No force unwrap and no `try!` (swift-format enforces it).
- User-facing strings are keys in `Localizable.xcstrings`, translated in `en` and `es`.
MD
printf 'apps/\n*.xcodeproj\n' > .gitignore
for app in Notes Tasks; do
  d="apps/$(tr '[:upper:]' '[:lower:]' <<<"$app")"
  starter "$d" "$app"; hooks "$d" 0
  sed 's/^# AGENTS.md$/# Conventions/' AGENTS.md > "$d/docs-conventions.tmp"; mkdir -p "$d/docs"; mv "$d/docs-conventions.tmp" "$d/docs/CONVENTIONS.md"
  printf '#!/usr/bin/env bash\n# Cleans DerivedData and simulator caches for %s.\nrm -rf .build DerivedData\n' "$app" > "$d/scripts/janitor.sh"
  printf 'janitor:\n\tbash scripts/janitor.sh\n' >> "$d/Makefile"
  printf '*.xcodeproj\n' > "$d/.gitignore"
  commit "$d"
done
commit .
