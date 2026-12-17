#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
configuration="${CONFIGURATION:-release}"
swift build -c "$configuration"
bin_dir="$(swift build -c "$configuration" --show-bin-path)"
app="$PWD/build/Frames.app"
# Replace just this generated bundle, never user captures.
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/Frames" "$app/Contents/MacOS/Frames"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp LICENSE "$app/Contents/Resources/LICENSE"
# Ad-hoc signing is for local development, not distribution/notarization.
# Set SIGNING_IDENTITY to your own certificate to keep a stable signed identity.
codesign --force --sign "${SIGNING_IDENTITY:--}" "$app"
printf '\nBuilt %s\nLaunch with: open "%s"\n' "$app" "$app"
