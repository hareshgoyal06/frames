#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Build from source so a stale app is never packaged accidentally.
CONFIGURATION=release ./scripts/build-app.sh
app="$PWD/build/Frames.app"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
architectures=$(lipo -archs "$app/Contents/MacOS/Frames")
case "$architectures" in
  arm64) architecture=arm64 ;;
  x86_64) architecture=x86_64 ;;
  "arm64 x86_64"|"x86_64 arm64") architecture=universal ;;
  *) printf 'Unsupported architecture list: %s\n' "$architectures" >&2; exit 1 ;;
esac

codesign --verify --strict "$app"
plutil -lint "$app/Contents/Info.plist"
staging=$(mktemp -d "$PWD/build/dmg-stage.XXXXXX")
trap 'rm -rf "$staging"' EXIT

ditto "$app" "$staging/Frames.app"
ln -s /Applications "$staging/Applications"
cp docs/INSTALL.txt "$staging/READ ME.txt"
cp LICENSE "$staging/LICENSE"

image="$PWD/build/Frames-$version-$architecture.dmg"
hdiutil create -volname "Frames $version" -srcfolder "$staging" -fs HFS+ -format UDZO -ov "$image"
hdiutil verify "$image"
(
  cd build
  shasum -a 256 "$(basename "$image")" > "$(basename "$image").sha256"
)
printf '\nDMG: %s\nChecksum: %s.sha256\n' "$image" "$image"
printf 'This script does not notarize the app or disk image.\n'
