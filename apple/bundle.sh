#!/bin/sh
# Builds build/IonoTTY.app, with --dmg also build/IonoTTY-<version>-macos.dmg.
#   --universal   arm64 + x86_64
#   --version X   the version written into Info.plist
# SIGN_IDENTITY signs with that identity (default: ad hoc). A "Developer ID Application" identity (or its SHA-1 with
# SIGN_DEVELOPER_ID=1) adds the hardened runtime and a timestamp, which notarization needs.
set -e
cd "$(dirname "$0")/.."
ARCHS="" DMG="" VERSION=""
while [ $# -gt 0 ]; do
  case "$1" in
    --universal) ARCHS="--arch arm64 --arch x86_64" ;;
    --dmg) DMG=1 ;;
    --version) VERSION="$2"; shift ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
  shift
done
# shellcheck disable=SC2086
swift build -c release --product IonoTTY $ARCHS
# shellcheck disable=SC2086
BIN=$(swift build -c release $ARCHS --show-bin-path)
APP=build/IonoTTY.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/IonoTTY" "$APP/Contents/MacOS/IonoTTY"
cp apple/Info.plist "$APP/Contents/Info.plist"
if [ -n "$VERSION" ]; then
  plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP/Contents/Info.plist"
fi
VERSION=$(plutil -extract CFBundleShortVersionString raw -o - "$APP/Contents/Info.plist")
cp apple/AppIcon.icns third_party/drtty/deeprtty.bin third_party/drtty/deeprtty.NOTICE LICENSE "$APP/Contents/Resources/"
IDENTITY="${SIGN_IDENTITY:--}"
case "$IDENTITY" in "Developer ID Application"*) SIGN_DEVELOPER_ID=1 ;; esac
if [ -n "${SIGN_DEVELOPER_ID:-}" ]; then
  codesign --force --options runtime --timestamp --entitlements apple/IonoTTY.entitlements --sign "$IDENTITY" "$APP"
else
  codesign --force --sign "$IDENTITY" "$APP"
fi
codesign --verify --strict "$APP"
echo "$APP"
if [ -n "$DMG" ]; then
  STAGE=build/dmg
  FILE="build/IonoTTY-$VERSION-macos.dmg"
  rm -rf "$STAGE" "$FILE"
  mkdir -p "$STAGE"
  cp -R "$APP" "$STAGE/"
  ln -s /Applications "$STAGE/Applications"
  hdiutil create -quiet -volname "IonoTTY $VERSION" -srcfolder "$STAGE" -format UDZO "$FILE"
  rm -rf "$STAGE"
  if [ -n "${SIGN_DEVELOPER_ID:-}" ]; then codesign --force --timestamp --sign "$IDENTITY" "$FILE"; fi
  echo "$FILE"
fi
