#!/usr/bin/env bash
#
# Builds DragFight in Release and packages it into a drag-and-drop .dmg.
#
# Usage:
#   ./scripts/build_dmg.sh
#
# Optional environment variables:
#   CODESIGN_IDENTITY   "Developer ID Application: Your Name (TEAMID)"  — sign with a real
#                        identity instead of ad-hoc. Recommended for sharing widely.
#   NOTARY_PROFILE      Name of a `notarytool` keychain profile to notarize + staple
#                        (requires CODESIGN_IDENTITY). Set up once with:
#                          xcrun notarytool store-credentials NOTARY_PROFILE \
#                            --apple-id you@example.com --team-id TEAMID --password app-specific-pw
#
set -euo pipefail

SCHEME="DragFight"
APP_NAME="DragFight"
CONFIG="Release"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build/dmg"
DERIVED="$BUILD_DIR/DerivedData"
STAGE="$BUILD_DIR/stage"
DIST_DIR="$ROOT_DIR/dist"

cd "$ROOT_DIR"

echo "==> Cleaning previous build artifacts"
rm -rf "$BUILD_DIR"
mkdir -p "$DERIVED" "$STAGE" "$DIST_DIR"

echo "==> Building $SCHEME ($CONFIG)"
xcodebuild \
  -project "DragFight.xcodeproj" \
  -scheme "$SCHEME" \
  -configuration "$CONFIG" \
  -derivedDataPath "$DERIVED" \
  -destination 'generic/platform=macOS' \
  clean build \
  | rg -i "error:|warning: .*never used|BUILD SUCCEEDED|BUILD FAILED" || true

APP_PATH="$DERIVED/Build/Products/$CONFIG/$APP_NAME.app"
if [[ ! -d "$APP_PATH" ]]; then
  echo "ERROR: build product not found at $APP_PATH" >&2
  exit 1
fi

# --- Code signing -----------------------------------------------------------
if [[ -n "${CODESIGN_IDENTITY:-}" ]]; then
  echo "==> Signing with Developer ID: $CODESIGN_IDENTITY"
  codesign --force --deep --options runtime --timestamp \
    --sign "$CODESIGN_IDENTITY" "$APP_PATH"
else
  echo "==> No CODESIGN_IDENTITY set — applying ad-hoc signature"
  echo "    (recipients must right-click > Open on first launch)"
  codesign --force --deep --sign - "$APP_PATH"
fi
codesign --verify --verbose "$APP_PATH" || true

# --- Version for the dmg name ----------------------------------------------
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
  "$APP_PATH/Contents/Info.plist" 2>/dev/null || echo "1.0")"
DMG_PATH="$DIST_DIR/$APP_NAME-$VERSION.dmg"

# --- Stage the .dmg contents (app + Applications shortcut) ------------------
echo "==> Staging disk image contents"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp -R "$APP_PATH" "$STAGE/$APP_NAME.app"
ln -s /Applications "$STAGE/Applications"
# Strip the quarantine flag we control locally (recipients downloading via a
# browser will still get a fresh quarantine flag from macOS).
xattr -cr "$STAGE/$APP_NAME.app" || true

# --- Build a styled dmg (background image + positioned icons) --------------
echo "==> Creating styled disk image"
BG_SRC="$ROOT_DIR/scripts/dmg-assets/background.png"
TMP_DMG="$BUILD_DIR/$APP_NAME-rw.dmg"
rm -f "$TMP_DMG" "$DMG_PATH"

# Read-write image with enough slack to add the background + Finder metadata.
SIZE_MB=$(( $(du -sm "$STAGE" | awk '{print $1}') + 40 ))
hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$STAGE" \
  -fs HFS+ \
  -format UDRW \
  -size "${SIZE_MB}m" \
  -ov \
  "$TMP_DMG" >/dev/null

# Detach any stale volumes with our name so they don't shadow the new mount.
for vol in "/Volumes/$APP_NAME" "/Volumes/$APP_NAME "*; do
  [[ -d "$vol" ]] && hdiutil detach "$vol" -force >/dev/null 2>&1 || true
done

ATTACH_OUT="$(hdiutil attach "$TMP_DMG" -readwrite -noverify -noautoopen)"
MOUNT_DIR="$(echo "$ATTACH_OUT" | rg -o '/Volumes/.*$' | tail -1)"
VOL_NAME="$(basename "$MOUNT_DIR")"
sleep 1

if [[ -f "$BG_SRC" && -n "$MOUNT_DIR" ]]; then
  mkdir -p "$MOUNT_DIR/.background"
  cp "$BG_SRC" "$MOUNT_DIR/.background/background.png"

  # Lay out the Finder window. Requires permission to control Finder; if that is
  # denied (e.g. headless), we fall back to an unstyled — but still working — dmg.
  if osascript <<EOF 2>/dev/null
tell application "Finder"
  tell disk "$VOL_NAME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {200, 120, 800, 520}
    set theViewOptions to the icon view options of container window
    set arrangement of theViewOptions to not arranged
    set icon size of theViewOptions to 100
    set background picture of theViewOptions to file ".background:background.png"
    set position of item "$APP_NAME.app" of container window to {150, 205}
    set position of item "Applications" of container window to {450, 205}
    update without registering applications
    delay 1
    close
  end tell
end tell
EOF
  then
    echo "    Applied window background and icon layout"
  else
    echo "    (could not script Finder — producing a plain layout)"
  fi
fi

sync
hdiutil detach "$MOUNT_DIR" >/dev/null || hdiutil detach "$MOUNT_DIR" -force >/dev/null || true

echo "==> Compressing to $DMG_PATH"
hdiutil convert "$TMP_DMG" -format UDZO -imagekey zlib-level=9 -ov -o "$DMG_PATH" >/dev/null
rm -f "$TMP_DMG"

# --- Optional notarization --------------------------------------------------
if [[ -n "${NOTARY_PROFILE:-}" && -n "${CODESIGN_IDENTITY:-}" ]]; then
  echo "==> Notarizing (profile: $NOTARY_PROFILE)"
  xcrun notarytool submit "$DMG_PATH" --keychain-profile "$NOTARY_PROFILE" --wait
  echo "==> Stapling"
  xcrun stapler staple "$DMG_PATH"
fi

echo ""
echo "Done: $DMG_PATH"
echo ""
echo "Recipients: open the .dmg, drag DragFight into Applications."
if [[ -z "${CODESIGN_IDENTITY:-}" ]]; then
  echo "First launch (unsigned build): right-click DragFight.app > Open > Open,"
  echo "or run:  xattr -dr com.apple.quarantine /Applications/DragFight.app"
fi
echo "Then grant Accessibility in System Settings > Privacy & Security."
