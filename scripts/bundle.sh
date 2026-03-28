#!/bin/bash
# BuddyPulse — macOS .app bundle builder
# Usage:
#   ./scripts/bundle.sh              # Release .app
#   ./scripts/bundle.sh --dmg        # Release .app + .dmg
#   ./scripts/bundle.sh --debug      # Debug .app
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

APP_NAME="BuddyPulse"
# Single source of truth: read version from Info.plist
PLIST="$PROJECT_DIR/Sources/BuddyPulseApp/Resources/Info.plist"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST")

# Parse arguments
BUILD_CONFIG="release"
CREATE_DMG=false
for arg in "$@"; do
    case "$arg" in
        --dmg) CREATE_DMG=true ;;
        --debug) BUILD_CONFIG="debug" ;;
    esac
done

DIST_DIR="$PROJECT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"

echo "🔨 Building ($BUILD_CONFIG)..."
cd "$PROJECT_DIR"
if [ "$BUILD_CONFIG" = "release" ]; then
    swift build -c release 2>&1 | tail -3
    BUILD_DIR=".build/release"
else
    swift build 2>&1 | tail -3
    BUILD_DIR=".build/debug"
fi

EXE="$BUILD_DIR/BuddyPulseApp"
BP_CLI="$BUILD_DIR/bp"
if [ ! -f "$EXE" ]; then
    echo "❌ Executable not found: $EXE"; exit 1
fi

# Find SPM resource bundle
RESOURCE_BUNDLE=""
for candidate in "$BUILD_DIR/BuddyPulse_BuddyPulseApp.bundle" "$BUILD_DIR/BuddyPulseApp_BuddyPulseApp.bundle"; do
    if [ -d "$candidate" ]; then
        RESOURCE_BUNDLE="$candidate"
        break
    fi
done

echo "📦 Creating $APP_NAME.app..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Copy executable
cp "$EXE" "$APP_BUNDLE/Contents/MacOS/BuddyPulseApp"

# Copy bp CLI tool alongside
if [ -f "$BP_CLI" ]; then
    cp "$BP_CLI" "$APP_BUNDLE/Contents/MacOS/bp"
    echo "  ✅ bp CLI included"
fi

# Copy Info.plist
cp "$PROJECT_DIR/Sources/BuddyPulseApp/Resources/Info.plist" "$APP_BUNDLE/Contents/"

# Copy icon
ICON_SRC="$PROJECT_DIR/Sources/BuddyPulseApp/Resources/AppIcon.icns"
if [ -f "$ICON_SRC" ]; then
    cp "$ICON_SRC" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
    echo "  ✅ App icon"
fi

# Copy SPM resource bundle (sprites etc.)
if [ -n "$RESOURCE_BUNDLE" ]; then
    cp -R "$RESOURCE_BUNDLE" "$APP_BUNDLE/Contents/Resources/"
    # Remove duplicate icon if SPM bundled it (icon is already in Contents/Resources/)
    rm -f "$APP_BUNDLE/Contents/Resources/$(basename "$RESOURCE_BUNDLE")/AppIcon.icns"
    echo "  ✅ Resource bundle: $(basename "$RESOURCE_BUNDLE")"
fi

# Write PkgInfo
echo -n "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"

# ── Code Signing ──────────────────────────────────────────────
# Try Developer ID first, fall back to ad-hoc signing.
# Ad-hoc signed apps still need `xattr -cr` on the receiving Mac,
# but they won't trigger the "damaged" dialog on the builder's own machine.
SIGN_IDENTITY="${CODESIGN_IDENTITY:-}"   # e.g. "Developer ID Application: ..."

if [ -n "$SIGN_IDENTITY" ]; then
    echo ""
    echo "🔏 Signing with identity: $SIGN_IDENTITY"
    codesign --force --deep --options runtime \
        --sign "$SIGN_IDENTITY" \
        "$APP_BUNDLE"
    echo "  ✅ Signed (Developer ID)"
else
    echo ""
    echo "🔏 Ad-hoc signing (no Developer ID)..."
    codesign --force --deep --sign - "$APP_BUNDLE"
    echo "  ✅ Ad-hoc signed"
fi

# Verify signature
codesign --verify --verbose=2 "$APP_BUNDLE" 2>&1 | head -3 || true

echo ""
echo "✅ $APP_NAME.app created at: $DIST_DIR/"
echo "   Size: $(du -sh "$APP_BUNDLE" | cut -f1)"

# Optional DMG
if $CREATE_DMG; then
    echo ""
    echo "💿 Creating DMG..."
    DMG_DIR="$DIST_DIR/dmg-stage"
    DMG_PATH="$DIST_DIR/$APP_NAME-$VERSION.dmg"
    rm -rf "$DMG_DIR" "$DMG_PATH"
    mkdir -p "$DMG_DIR"
    cp -R "$APP_BUNDLE" "$DMG_DIR/"
    ln -s /Applications "$DMG_DIR/Applications"

    hdiutil create -volname "$APP_NAME" -srcfolder "$DMG_DIR" \
        -ov -format UDZO "$DMG_PATH" 2>/dev/null
    rm -rf "$DMG_DIR"

    # Sign the DMG too (if Developer ID available)
    if [ -n "$SIGN_IDENTITY" ]; then
        codesign --force --sign "$SIGN_IDENTITY" "$DMG_PATH"
        echo "  ✅ DMG signed"
    fi

    echo "✅ DMG created: $DMG_PATH"
    echo "   Size: $(du -sh "$DMG_PATH" | cut -f1)"
fi

echo ""
echo "🚀 Run with:  open $APP_BUNDLE"
echo ""
echo "📋 If users see '已损坏，无法打开' after installing, run:"
echo "   xattr -cr /Applications/$APP_NAME.app"
