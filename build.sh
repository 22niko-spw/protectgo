#!/bin/bash
# Build, self-test and install Mode voyage into ~/Applications.
set -euo pipefail
cd "$(dirname "$0")"
team="$(security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject -nameopt multiline | awk -F' = ' '/organizationalUnitName/ {print $2}')"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
xcodebuild -project ModeVoyage.xcodeproj -target ModeVoyage -configuration Release -quiet \
  DEVELOPMENT_TEAM="$team" SYMROOT="$out" OBJROOT="$out/obj" build
app="$out/Release/ModeVoyage.app"
codesign --verify --deep --strict "$app"
"$app/Contents/MacOS/ModeVoyage" --self-test
[ "${1:-}" = "--no-install" ] && exit 0
mkdir -p ~/Applications
rm -rf ~/Applications/ModeVoyage.app
ditto "$app" ~/Applications/ModeVoyage.app
echo "Installed: ~/Applications/ModeVoyage.app"
