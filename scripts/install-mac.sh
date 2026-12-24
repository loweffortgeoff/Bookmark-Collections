#!/bin/bash
# Install a persistent, signed Mac test copy alongside the App Store app.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

if [[ "${CONFIGURATION:-Debug}" != Debug ]]; then
  echo "Only Debug is isolated on Mac. Use Archive for distribution." >&2
  exit 1
fi

APP_NAME="Tucked Testing"
BUNDLE_ID="com.loweffortapps.BookmarkCollections.Testing"
DERIVED_DATA_PATH="build/Testing.noindex"
BUILT_APP="$DERIVED_DATA_PATH/Build/Products/Debug/$APP_NAME.app"
INSTALL_PATH="$HOME/Applications/$APP_NAME.app"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

verify_identity() {
  local path="$1" expected="$2"
  if [[ -L "$path" || ! -d "$path" || "$(plutil -extract CFBundleIdentifier raw "$path/Contents/Info.plist")" != "$expected" ]]; then
    echo "Refusing unexpected bundle at $path (expected $expected)." >&2
    exit 1
  fi
}

xcodebuild build -project BookmarkCollections.xcodeproj -scheme BookmarkCollections \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED_DATA_PATH" -allowProvisioningUpdates

verify_identity "$BUILT_APP" "$BUNDLE_ID"
verify_identity "$BUILT_APP/Contents/PlugIns/BookmarkShareExtension.appex" "$BUNDLE_ID.ShareExtension"
verify_identity "$BUILT_APP/Contents/PlugIns/TuckedWidgetsExtension.appex" "$BUNDLE_ID.TuckedWidgets"
codesign --verify --deep --strict "$BUILT_APP"

mkdir -p "$HOME/Applications"
if [[ -e "$INSTALL_PATH" || -L "$INSTALL_PATH" ]]; then
  verify_identity "$INSTALL_PATH" "$BUNDLE_ID"
fi
if pgrep -x "$APP_NAME" >/dev/null; then
  echo "Quit Tucked Testing before reinstalling. Leave Tucked running." >&2
  exit 1
fi

# Stage the copy before retiring the previous testing bundle.
stage=$(mktemp -d "$HOME/Applications/.tucked-install.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
ditto "$BUILT_APP" "$stage/$APP_NAME.app"
if [[ -d "$INSTALL_PATH" ]]; then
  /usr/bin/trash "$INSTALL_PATH"
fi
mv "$stage/$APP_NAME.app" "$INSTALL_PATH"
"$LSREGISTER" -u "$BUILT_APP" || true
"$LSREGISTER" -f "$INSTALL_PATH"
open "$INSTALL_PATH"
echo "Installed and launched $INSTALL_PATH"
