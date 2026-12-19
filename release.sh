#!/bin/bash
# Build the download for people without Xcode: signed with Developer ID and notarized by Apple.
# Sends the app to Apple for checking. Publishes nothing: the result stays in dist/.
#
# Needed once, with a paid Apple Developer account:
#   1. Xcode > Settings > Accounts > Manage Certificates > + > Developer ID Application
#   2. xcrun notarytool store-credentials protectgo
set -euo pipefail
cd "$(dirname "$0")"
identity="$(security find-identity -v -p codesigning | awk -F'"' '/"Developer ID Application:/ {print $2; exit}')"
if [ -z "$identity" ]; then
  echo "No \"Developer ID Application\" certificate: see the top of this script." >&2
  exit 1
fi
team="$(sed -E 's/.*\(([A-Z0-9]+)\)$/\1/' <<< "$identity")"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
xcodebuild -project ProtectGo.xcodeproj -target ProtectGo -configuration Release -quiet \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$identity" DEVELOPMENT_TEAM="$team" \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO OTHER_CODE_SIGN_FLAGS=--timestamp SYMROOT="$out" OBJROOT="$out/obj" build
app="$out/Release/ProtectGo.app"
codesign --verify --deep --strict "$app"
# Debugging information would reveal where the app was built.
if grep -rqF "$HOME/" "$app"; then
  echo "Refusing an app that contains a path of this Mac." >&2
  exit 1
fi
"$app/Contents/MacOS/ProtectGo" --self-test

ditto -c -k --keepParent "$app" "$out/upload.zip"
xcrun notarytool submit "$out/upload.zip" --keychain-profile protectgo --wait
# Fails when Apple refused the app, so a refused build never reaches dist/.
xcrun stapler staple "$app"
spctl --assess --type execute --verbose "$app"

version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
mkdir -p dist
ditto -c -k --keepParent "$app" "dist/ProtectGo-$version.zip"
shasum -a 256 "dist/ProtectGo-$version.zip"
