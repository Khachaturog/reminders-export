#!/usr/bin/env bash
# Run once on the release owner's Mac. The private key stays in the login Keychain
# and is uploaded directly to an encrypted GitHub Actions secret.
set -euo pipefail
umask 077
[[ "$(uname -s)" == Darwin ]] || { echo "Run on your Mac." >&2; exit 1; }
command -v gh >/dev/null || { echo "Install GitHub CLI (brew install gh), then retry." >&2; exit 1; }
gh auth status --hostname github.com >/dev/null 2>&1 || { echo "Run: gh auth login --hostname github.com --web"; exit 1; }
repo=Khachaturog/reminders-export
account=org.remindersexport.app
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
curl --fail --location --silent --show-error https://github.com/sparkle-project/Sparkle/releases/download/2.11.1/Sparkle-2.11.1.tar.xz -o "$tmp/sparkle.tar.xz"
printf '%s  %s\n' d1ab0b72bb04127d1bc3c530a65521a69399149c772d18937e4b5a18a73ade98 "$tmp/sparkle.tar.xz" | shasum -a 256 -c
tar -xf "$tmp/sparkle.tar.xz" -C "$tmp"
keytool="$(find "$tmp" -type f -name generate_keys -print -quit)"
[[ -x "$keytool" ]] || { echo "Sparkle key tool missing"; exit 1; }
"$keytool" --account "$account"
public_key="$("$keytool" --account "$account" -p)"
# Never rotate an already configured key simply by running the script again.
existing="$(gh variable list --repo "$repo" --json name,value --jq '[.[] | select(.name == "SPARKLE_PUBLIC_KEY") | .value] | first // ""')"
if [[ -n "$existing" && "$existing" != "$public_key" ]]; then
    echo "A different public key is already configured. Import the original key into Keychain; do not rotate." >&2
    exit 1
fi
"$keytool" --account "$account" -x "$tmp/private-key"
gh variable set SPARKLE_PUBLIC_KEY --repo "$repo" --body "$public_key"
gh secret set SPARKLE_PRIVATE_KEY --repo "$repo" < "$tmp/private-key"
echo "Signing configured. Keep the Keychain entry (account: $account) and make an encrypted backup."
echo "Run the macOS build and test workflow on main: https://github.com/$repo/actions/workflows/build.yml"
