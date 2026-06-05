#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${1:-release}"
APP_DIR="$ROOT/build/Shotglass.app"

swift build -c "$CONFIG" --package-path "$ROOT"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
cp "$ROOT/Packaging/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$ROOT/.build/$CONFIG/Shotglass" "$APP_DIR/Contents/MacOS/Shotglass"
chmod +x "$APP_DIR/Contents/MacOS/Shotglass"

echo "$APP_DIR"
