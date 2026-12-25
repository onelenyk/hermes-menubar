#!/bin/sh
set -eu

cd "$(dirname "$0")"

APP="dist/HermesMenuBar.app"
BIN="$APP/Contents/MacOS/HermesMenuBar"
ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macosx13.0"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -swift-version 5 -target "$TARGET" \
    -framework AppKit -framework ServiceManagement \
    -o "$BIN" Sources/main.swift

cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi
printf 'APPL????' > "$APP/Contents/PkgInfo"
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true

echo "Built $APP"
