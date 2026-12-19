#!/bin/bash
# Build, self-test and install ProtectGo into ~/Applications.
set -euo pipefail
cd "$(dirname "$0")"
team="$(security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject -nameopt multiline | awk -F' = ' '/organizationalUnitName/ {print $2}')"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
xcodebuild -project ProtectGo.xcodeproj -target ProtectGo -configuration Release -quiet \
  DEVELOPMENT_TEAM="$team" SYMROOT="$out" OBJROOT="$out/obj" build
app="$out/Release/ProtectGo.app"
codesign --verify --deep --strict "$app"
for bundle in "$app" "$app"/Contents/PlugIns/*.appex; do
  entitlements="$(codesign -d --entitlements - "$bundle" 2>/dev/null)"
  if grep -q get-task-allow <<< "$entitlements"; then
    echo "Refusing a debuggable build: $bundle" >&2
    exit 1
  fi
done
"$app/Contents/MacOS/ProtectGo" --self-test
[ "${1:-}" = "--no-install" ] && exit 0
mkdir -p ~/Applications
rm -rf ~/Applications/ProtectGo.app
# The app was first called ModeVoyage: two copies sharing one identifier would confuse macOS.
if [ -d ~/Applications/ModeVoyage.app ]; then
  mv ~/Applications/ModeVoyage.app ~/.Trash/"ModeVoyage $(date +%Y-%m-%d-%H%M%S).app"
  echo "Moved the old ModeVoyage.app to the Trash."
fi
ditto "$app" ~/Applications/ProtectGo.app
echo "Installed: ~/Applications/ProtectGo.app"
if pgrep -x 'ProtectGo|ModeVoyage' > /dev/null; then
  echo "The previous version is still running: quit and reopen ProtectGo."
fi
