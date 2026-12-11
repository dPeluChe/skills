# shellcheck shell=bash
# Sourced by the ios-* fixtures: a fresh repo with the app folders, and the privacy manifest each varies.
set -euo pipefail
g() { git -c user.name=Dev -c user.email=dev@example.test "$@"; }
g init -q -b main .
mkdir -p App/Sources App/Resources

ios_privacy() { # <category> <reason> for one declared required-reason API, or none
  if [[ "$1" == none ]]; then
    printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>NSPrivacyAccessedAPITypes</key><array/></dict></plist>\n' \
      > App/Resources/PrivacyInfo.xcprivacy
    return
  fi
  cat > App/Resources/PrivacyInfo.xcprivacy <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
	<key>NSPrivacyAccessedAPITypes</key>
	<array><dict>
		<key>NSPrivacyAccessedAPIType</key><string>NSPrivacyAccessedAPICategory$1</string>
		<key>NSPrivacyAccessedAPITypeReasons</key><array><string>$2</string></array>
	</dict></array>
</dict></plist>
PLIST
}

ios_commit() { g add -A; g commit -qm init; }
