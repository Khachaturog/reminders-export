#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -n "${SPARKLE_PRIVATE_KEY:-}" && -n "${SPARKLE_PUBLIC_KEY:-}" ]] || { echo "Signing keys not configured." >&2; exit 1; }
tool="$(find .build/artifacts -type f -name sign_update -print -quit)"
[[ -x "$tool" ]] || { echo "Sparkle signing tool missing" >&2; exit 1; }
app="dist/Reminders Export.app"
stem="$(python3 Scripts/release-name.py "$app/Contents/Info.plist")"
zip="dist/$stem.zip"
version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")"
build="$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$app/Contents/Info.plist")"
[[ "$(/usr/libexec/PlistBuddy -c 'Print SUPublicEDKey' "$app/Contents/Info.plist")" == "$SPARKLE_PUBLIC_KEY" ]]
# Stream the secret to the official signer; never include it in arguments/logs/artifacts.
signature="$(printf '%s' "$SPARKLE_PRIVATE_KEY" | "$tool" --ed-key-file - -p "$zip")"
UPDATE_SIGNATURE="$signature" swift Scripts/verify-update.swift "$zip"
python3 Scripts/make-appcast.py --version "$version" --build "$build" --signature "$signature" --archive "$zip" --output dist/appcast.xml
printf '%s' "$SPARKLE_PRIVATE_KEY" | "$tool" --ed-key-file - dist/appcast.xml
printf '%s' "$SPARKLE_PRIVATE_KEY" | "$tool" --ed-key-file - --verify dist/appcast.xml
/usr/bin/shasum -a 256 "$zip" | sed 's@  .*/@  @' > "$zip.sha256"
