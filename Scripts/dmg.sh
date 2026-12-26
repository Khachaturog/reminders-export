#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != Darwin ]]; then
    echo 'Creating the application DMG requires macOS and hdiutil.' >&2
    exit 1
fi
app="$PWD/dist/Reminders Export.app"
[[ -f "$app/Contents/MacOS/RemindersExport" ]] || { echo 'Build the app first: ./Scripts/build.sh --universal' >&2; exit 1; }
/usr/bin/codesign --verify --deep --strict "$app"
stage="$(mktemp -d "${TMPDIR:-/tmp}/reminders-export-dmg.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
/usr/bin/ditto "$app" "$stage/Reminders Export.app"
ln -s /Applications "$stage/Applications"
stem="$(python3 Scripts/release-name.py "$app/Contents/Info.plist")"
image="$PWD/dist/$stem.dmg"
/usr/bin/hdiutil create -ov -volname 'Reminders Export' -srcfolder "$stage" -format UDZO -fs HFS+ "$image"
/usr/bin/hdiutil verify "$image"
# Mount read-only and verify the exact app to be distributed.
mountpoint="$(mktemp -d "${TMPDIR:-/tmp}/reminders-export-mount.XXXXXX")"
trap '/usr/bin/hdiutil detach "$mountpoint" >/dev/null 2>&1 || true; rmdir "$mountpoint" || true; rm -rf "$stage"' EXIT
/usr/bin/hdiutil attach "$image" -readonly -nobrowse -mountpoint "$mountpoint" >/dev/null
/usr/bin/codesign --verify --deep --strict "$mountpoint/Reminders Export.app"
[[ -L "$mountpoint/Applications" ]] && [[ "$(readlink "$mountpoint/Applications")" == '/Applications' ]]
/usr/bin/hdiutil detach "$mountpoint" >/dev/null
rmdir "$mountpoint"
trap 'rm -rf "$stage"' EXIT
/usr/bin/shasum -a 256 "$image" | sed 's@  .*/@  @' > "$image.sha256"
printf '\nDisk image: %s\n' "$image"
