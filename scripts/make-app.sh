#!/bin/bash
# Builds dist/Legenda.app. Set LEGENDA_SIGN_ID to a code signing identity to sign with it.
set -euo pipefail
cd "$(dirname "$0")/.."

app=dist/Legenda.app

swift build -c release --product Legenda
binary="$(swift build -c release --product Legenda --show-bin-path)/Legenda"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/Legenda"
cp Resources/Info.plist "$app/Contents/Info.plist"
plutil -lint -s "$app/Contents/Info.plist"

if [ -z "${LEGENDA_SIGN_ID:-}" ]; then
    echo "warning: LEGENDA_SIGN_ID is not set, so the app is signed ad hoc." >&2
    echo "warning: macOS may ask for the screen recording permission again after each build." >&2
fi
codesign --force --sign "${LEGENDA_SIGN_ID:--}" "$app"
echo "Built $app"
