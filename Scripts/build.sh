#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != Darwin ]]; then
    echo 'Build requires macOS 14+ and Xcode or Command Line Tools.' >&2
    exit 1
fi
args=(--configuration release)
if [[ "${1:-}" == --universal ]]; then
    args+=(--arch arm64 --arch x86_64)
elif [[ $# != 0 ]]; then
    echo "Usage: $0 [--universal]" >&2; exit 2
fi
swift build "${args[@]}"
bin_dir="$(swift build "${args[@]}" --show-bin-path)"
app="$PWD/dist/Reminders Export.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "$bin_dir/RemindersExport" "$app/Contents/MacOS/RemindersExport"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
/usr/bin/plutil -lint "$app/Contents/Info.plist"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
if [[ "${1:-}" == --universal ]]; then
    /usr/bin/lipo "$app/Contents/MacOS/RemindersExport" -verify_arch arm64 x86_64
fi
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app" "$PWD/dist/RemindersExport-macOS.zip"
printf '\nBuilt: %s\nArchive: %s\n' "$app" "$PWD/dist/RemindersExport-macOS.zip"
