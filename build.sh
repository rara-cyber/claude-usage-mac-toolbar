#!/bin/bash
set -e

cd "$(dirname "$0")"

APP_NAME="Claude Usage Bar"
BINARY="ClaudeUsage"
DIST="dist"
APP="$DIST/$APP_NAME.app"

echo "Compiling Swift..."
swiftc \
    -O \
    -framework AppKit \
    -framework Security \
    -swift-version 5 \
    -o "$BINARY" \
    Sources/*.swift

echo "Creating app bundle..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

echo "Generating .icns icon..."
ICONSET=$(mktemp -d)/AppIcon.iconset
mkdir -p "$ICONSET"
sips -z 16 16     claude-bar-app-icon.png --out "$ICONSET/icon_16x16.png"      > /dev/null
sips -z 32 32     claude-bar-app-icon.png --out "$ICONSET/icon_16x16@2x.png"   > /dev/null
sips -z 32 32     claude-bar-app-icon.png --out "$ICONSET/icon_32x32.png"      > /dev/null
sips -z 64 64     claude-bar-app-icon.png --out "$ICONSET/icon_32x32@2x.png"   > /dev/null
sips -z 128 128   claude-bar-app-icon.png --out "$ICONSET/icon_128x128.png"    > /dev/null
sips -z 256 256   claude-bar-app-icon.png --out "$ICONSET/icon_128x128@2x.png" > /dev/null
sips -z 256 256   claude-bar-app-icon.png --out "$ICONSET/icon_256x256.png"    > /dev/null
sips -z 512 512   claude-bar-app-icon.png --out "$ICONSET/icon_256x256@2x.png" > /dev/null
sips -z 512 512   claude-bar-app-icon.png --out "$ICONSET/icon_512x512.png"    > /dev/null
sips -z 1024 1024 claude-bar-app-icon.png --out "$ICONSET/icon_512x512@2x.png" > /dev/null
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

mv "$BINARY" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
cp LICENSE "$APP/Contents/Resources/"

# Local signing can preserve Keychain grants across rebuilds. CI must never
# select a certificate automatically. An explicit identity overrides either default.
if [[ -z "${CODESIGN_IDENTITY:-}" ]]; then
    if [[ -n "${CI:-}" ]]; then
        CODESIGN_IDENTITY="-"
    else
        CODESIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' 'NR==1{print $2}')"
    fi
fi

if [[ "$CODESIGN_IDENTITY" == "-" ]]; then
    codesign --force --sign - "$APP"
elif [[ -n "$CODESIGN_IDENTITY" ]]; then
    # codesign diagnostics can include the name on a personal certificate.
    if ! codesign --force --sign "$CODESIGN_IDENTITY" "$APP" >/dev/null 2>&1; then
        echo "Signing failed. Check the certificate and private key, or set CODESIGN_IDENTITY=- for an ad hoc build." >&2
        exit 1
    fi
else
    echo "No local signing identity found. macOS may ask for Keychain access again after a rebuild."
fi

echo "Done: $APP"

if [[ "$1" == "--install" ]]; then
    INSTALLED="/Applications/$APP_NAME.app"
    echo ""
    echo "Installing to $INSTALLED..."
    pkill -x "$BINARY" 2>/dev/null || true
    rm -rf "$INSTALLED"
    cp -R "$APP" "/Applications/"
    open "$INSTALLED"
    echo "Installed and launched."
else
    echo ""
    echo "Run with:        open \"$APP\""
    echo "Install + run:   ./build.sh --install"
fi
