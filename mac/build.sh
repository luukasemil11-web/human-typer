#!/bin/bash
# Builds "Human Typer.app" (Apple Silicon + Intel) and HumanTyper-mac.zip.
# Needs only the Xcode command line tools: xcode-select --install
set -euo pipefail
cd "$(dirname "$0")"
OUT=build
APP="$OUT/Human Typer.app"
rm -rf "$OUT" && mkdir -p "$APP/Contents/MacOS"

for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$arch-apple-macos11.0" HumanTyper.swift -o "$OUT/HumanTyper-$arch"
done
lipo -create "$OUT/HumanTyper-arm64" "$OUT/HumanTyper-x86_64" -output "$APP/Contents/MacOS/HumanTyper"
cp Info.plist "$APP/Contents/Info.plist"

# Ad-hoc signature: required to run on Apple Silicon. Not a paid Apple ID signature.
codesign --force --deep --sign - "$APP"

ditto -c -k --keepParent "$APP" "$OUT/HumanTyper-mac.zip"
echo "Built $APP and $OUT/HumanTyper-mac.zip"
