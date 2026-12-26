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
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "$bin_dir/RemindersExport" "$app/Contents/MacOS/RemindersExport"
cp Resources/Info.plist "$app/Contents/Info.plist"
# Sparkle is a verified SwiftPM binary XCFramework. Embed the universal slice
# and preserve symlinks, executable permissions and nested signatures.
framework="$(find .build/artifacts -type d -name Sparkle.framework -print -quit)"
[[ -n "$framework" ]] || { echo "Sparkle.framework not found" >&2; exit 1; }
mkdir -p "$app/Contents/Frameworks"
/usr/bin/ditto "$framework" "$app/Contents/Frameworks/Sparkle.framework"
/usr/bin/codesign --verify --deep --strict "$app/Contents/Frameworks/Sparkle.framework"
if [[ -n "${SPARKLE_PUBLIC_KEY:-}" ]]; then
    # Public key only; private key is never part of a build or app bundle.
    python3 -c 'import base64,os; assert len(base64.b64decode(os.environ["SPARKLE_PUBLIC_KEY"], validate=True)) == 32'
    /usr/libexec/PlistBuddy -c "Add SUPublicEDKey string $SPARKLE_PUBLIC_KEY" "$app/Contents/Info.plist"
fi
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
/usr/bin/plutil -lint "$app/Contents/Info.plist"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --deep --strict "$app"
if [[ "${1:-}" == --universal ]]; then
    /usr/bin/lipo "$app/Contents/MacOS/RemindersExport" -verify_arch arm64 x86_64
    /usr/bin/lipo "$app/Contents/Frameworks/Sparkle.framework/Sparkle" -verify_arch arm64 x86_64
fi
stem="$(python3 Scripts/release-name.py "$app/Contents/Info.plist")"
archive="$PWD/dist/$stem.zip"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app" "$archive"
printf '\nBuilt: %s\nArchive: %s\n' "$app" "$archive"
