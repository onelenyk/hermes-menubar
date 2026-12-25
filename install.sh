#!/bin/sh
set -eu

cd "$(dirname "$0")"

./build.sh

DEST="${1:-$HOME/Applications}"
mkdir -p "$DEST"
rm -rf "$DEST/HermesMenuBar.app"
cp -R dist/HermesMenuBar.app "$DEST/HermesMenuBar.app"
echo "Installed to $DEST/HermesMenuBar.app"
echo "Open it with: open \"$DEST/HermesMenuBar.app\""
