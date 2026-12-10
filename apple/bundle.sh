#!/bin/sh
# Builds build/IonoTTY.app. SIGN_IDENTITY="Apple Development: …" keeps the microphone permission across rebuilds;
# the default is an ad-hoc signature.
set -e
cd "$(dirname "$0")/.."
swift build -c release --product IonoTTY
APP=build/IonoTTY.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/IonoTTY" "$APP/Contents/MacOS/IonoTTY"
cp apple/Info.plist "$APP/Contents/Info.plist"
cp third_party/drtty/deeprtty.bin third_party/drtty/deeprtty.NOTICE LICENSE "$APP/Contents/Resources/"
codesign --force --sign "${SIGN_IDENTITY:--}" "$APP"
echo "$APP"
