#!/usr/bin/env bash
# Build and package Tidespeed.app (SwiftUI native) into a DMG.
#
# Usage:
#   scripts/build-app.sh <channel> <version>
#     channel: arm64 | amd64 | universal
#     version: release version without the v prefix (e.g. 2.0.1)
#
# Prerequisites (built by the workflow, or by hand for a local build):
#   macos-native/Frameworks/libgopeed.dylib   Go core, arch must match channel
#                                             (universal: fat arm64+x86_64)
#   macos-native/exec/host                    native-messaging host binary
#   macos-native/exec/updater                 updater binary
# HOST_BIN / UPDATER_BIN env vars can point elsewhere.
#
# Output:
#   macos-native/dist/Tidespeed.app
#   macos-native/dist/Tidespeed-v<version>-macos[-arm64|-amd64].dmg
#   (universal has no suffix, same naming as the Flutter build)
set -euo pipefail

CHANNEL="${1:-}"
VERSION="${2:-}"
VERSION="${VERSION#v}"

case "$CHANNEL" in
  arm64|amd64|universal) ;;
  *)
    echo "error: channel must be arm64, amd64 or universal (got: '${CHANNEL}')" >&2
    echo "usage: $0 <arm64|amd64|universal> <version>" >&2
    exit 1
    ;;
esac
if [ -z "$VERSION" ]; then
  echo "error: version is required (e.g. 2.0.1)" >&2
  echo "usage: $0 <arm64|amd64|universal> <version>" >&2
  exit 1
fi
if [ "$(uname -s)" != "Darwin" ]; then
  echo "error: this script packages a macOS app and must run on macOS" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
NATIVE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(cd "$NATIVE_DIR/.." && pwd)"
DIST_DIR="$NATIVE_DIR/dist"
APP_DIR="$DIST_DIR/Tidespeed.app"
DYLIB="$NATIVE_DIR/Frameworks/libgopeed.dylib"
HOST_BIN="${HOST_BIN:-$NATIVE_DIR/exec/host}"
UPDATER_BIN="${UPDATER_BIN:-$NATIVE_DIR/exec/updater}"
ICON_SRC_DIR="$REPO_ROOT/ui/flutter/macos/Runner/Assets.xcassets/AppIcon.appiconset"

export MACOSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-13.0}"

# --- helpers ---------------------------------------------------------------

# Sorted arch list of a Mach-O file, e.g. "arm64" or "arm64 x86_64".
archs_of() {
  lipo -archs "$1" | tr ' ' '\n' | sort | tr '\n' ' ' | sed 's/ $//'
}

want_archs() {
  case "$CHANNEL" in
    arm64) echo "arm64" ;;
    amd64) echo "x86_64" ;;
    universal) echo "arm64 x86_64" ;;
  esac
}

# Fail loudly if a binary's arch does not match the channel, so a
# mislabeled DMG can never ship silently.
check_arch() {
  local file="$1" got want
  got="$(archs_of "$file")"
  want="$(want_archs)"
  echo "  $file: $got"
  if [ "$got" != "$want" ]; then
    echo "error: arch mismatch for $file: channel=$CHANNEL want='$want' got='$got'" >&2
    exit 1
  fi
}

# --- prerequisites ---------------------------------------------------------

for f in "$DYLIB" "$HOST_BIN" "$UPDATER_BIN"; do
  if [ ! -f "$f" ]; then
    echo "error: missing prerequisite: $f" >&2
    echo "Build the Go pieces first (see macos-native/README.md), e.g.:" >&2
    echo "  go build -tags nosqlite -buildmode=c-shared -o macos-native/Frameworks/libgopeed.dylib github.com/GopeedLab/gopeed/bind/desktop" >&2
    echo "  go build -o macos-native/exec/host github.com/GopeedLab/gopeed/cmd/host" >&2
    echo "  go build -o macos-native/exec/updater github.com/GopeedLab/gopeed/cmd/updater" >&2
    exit 1
  fi
done

echo "== channel=$CHANNEL version=$VERSION =="
echo "== prerequisite archs (must match channel before the long build) =="
check_arch "$DYLIB"
check_arch "$HOST_BIN"
check_arch "$UPDATER_BIN"

# Normalize the dylib install name BEFORE linking: whatever path Go baked
# in as the id is what the app binary records as its load command, and the
# Package.swift rpath (@executable_path/../Frameworks) only resolves
# @rpath/libgopeed.dylib.
if command -v install_name_tool >/dev/null 2>&1; then
  install_name_tool -id "@rpath/libgopeed.dylib" "$DYLIB"
fi

# --- swift build -----------------------------------------------------------

# Prints the built binary path on stdout; all build output goes to stderr
# so failures stay visible in the log and set -e can catch them.
build_one() {
  local arch="$1"
  echo "== swift build -c release --arch $arch ==" >&2
  (cd "$NATIVE_DIR" && swift build -c release --arch "$arch") >&2
  local bin_path
  bin_path="$(cd "$NATIVE_DIR" && swift build -c release --arch "$arch" --show-bin-path)"
  echo "$bin_path/Tidespeed"
}

mkdir -p "$DIST_DIR"
STAGE_BIN="$DIST_DIR/.Tidespeed-bin"
rm -f "$STAGE_BIN"
case "$CHANNEL" in
  arm64)
    built_bin="$(build_one arm64)"
    cp "$built_bin" "$STAGE_BIN"
    BIN_DIR="$(dirname "$built_bin")"
    ;;
  amd64)
    built_bin="$(build_one x86_64)"
    cp "$built_bin" "$STAGE_BIN"
    BIN_DIR="$(dirname "$built_bin")"
    ;;
  universal)
    arm_bin="$(build_one arm64)"
    x86_bin="$(build_one x86_64)"
    lipo -create -output "$STAGE_BIN" "$arm_bin" "$x86_bin"
    BIN_DIR="$(dirname "$arm_bin")"
    ;;
esac
chmod +x "$STAGE_BIN"

# --- assemble Tidespeed.app ------------------------------------------------

echo "== assembling $APP_DIR =="
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Frameworks" "$APP_DIR/Contents/Resources"

cp "$STAGE_BIN" "$APP_DIR/Contents/MacOS/Tidespeed"
rm -f "$STAGE_BIN"
cp "$DYLIB" "$APP_DIR/Contents/Frameworks/libgopeed.dylib"
# host/updater ride along in Contents/MacOS (native-host registration in
# the Swift app is not wired up yet, but the binaries ship so it can be).
cp "$HOST_BIN" "$APP_DIR/Contents/MacOS/host"
cp "$UPDATER_BIN" "$APP_DIR/Contents/MacOS/updater"
chmod +x "$APP_DIR/Contents/MacOS/Tidespeed" \
         "$APP_DIR/Contents/MacOS/host" \
         "$APP_DIR/Contents/MacOS/updater"

# SwiftPM resource bundles (Bundle.module) sit next to the binary; the
# app crashes at runtime if they are not shipped inside the .app.
for bundle in "$BIN_DIR"/*.bundle; do
  [ -e "$bundle" ] || continue
  echo "bundling resource bundle: $(basename "$bundle")"
  cp -R "$bundle" "$APP_DIR/Contents/Resources/"
done

sed "s/__VERSION__/$VERSION/g" "$NATIVE_DIR/Resources/Info.plist" \
  > "$APP_DIR/Contents/Info.plist"
plutil -lint "$APP_DIR/Contents/Info.plist"
printf 'APPL????' > "$APP_DIR/Contents/PkgInfo"

# Safety net: if the recorded load command is still not the @rpath form
# (e.g. a stale .build cache linked before the id was normalized), fix it
# in the bundled binary before signing.
load_cmd="$(otool -L "$APP_DIR/Contents/MacOS/Tidespeed" | awk '/libgopeed\.dylib/ {print $1; exit}')"
echo "libgopeed load command: ${load_cmd:-<none>}"
if [ -z "$load_cmd" ]; then
  echo "error: app binary does not link libgopeed.dylib" >&2
  exit 1
fi
if [ "$load_cmd" != "@rpath/libgopeed.dylib" ]; then
  echo "rewriting load command to @rpath/libgopeed.dylib"
  install_name_tool -change "$load_cmd" "@rpath/libgopeed.dylib" \
    "$APP_DIR/Contents/MacOS/Tidespeed"
fi

# --- icon ------------------------------------------------------------------

if [ -f "$NATIVE_DIR/Resources/AppIcon.icns" ]; then
  cp "$NATIVE_DIR/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
else
  echo "== generating AppIcon.icns from $ICON_SRC_DIR =="
  iconset="$(mktemp -d)/AppIcon.iconset"
  mkdir -p "$iconset"
  # iconutil wants exact names; map the Flutter asset sizes onto them.
  cp "$ICON_SRC_DIR/app_icon_16.png"   "$iconset/icon_16x16.png"
  cp "$ICON_SRC_DIR/app_icon_32.png"   "$iconset/icon_16x16@2x.png"
  cp "$ICON_SRC_DIR/app_icon_32.png"   "$iconset/icon_32x32.png"
  cp "$ICON_SRC_DIR/app_icon_64.png"   "$iconset/icon_32x32@2x.png"
  cp "$ICON_SRC_DIR/app_icon_128.png"  "$iconset/icon_128x128.png"
  cp "$ICON_SRC_DIR/app_icon_256.png"  "$iconset/icon_128x128@2x.png"
  cp "$ICON_SRC_DIR/app_icon_256.png"  "$iconset/icon_256x256.png"
  cp "$ICON_SRC_DIR/app_icon_512.png"  "$iconset/icon_256x256@2x.png"
  cp "$ICON_SRC_DIR/app_icon_512.png"  "$iconset/icon_512x512.png"
  cp "$ICON_SRC_DIR/app_icon_1024.png" "$iconset/icon_512x512@2x.png"
  iconutil -c icns -o "$APP_DIR/Contents/Resources/AppIcon.icns" "$iconset"
  rm -rf "$(dirname "$iconset")"
fi

# --- sign (ad-hoc) ---------------------------------------------------------
# No hardened runtime: with ad-hoc signing there is no Team ID, and
# library validation would refuse to load the bundled libgopeed.dylib.
# Sign nested code first, then the bundle.

echo "== ad-hoc signing =="
codesign --force --sign - "$APP_DIR/Contents/Frameworks/libgopeed.dylib"
codesign --force --sign - "$APP_DIR/Contents/MacOS/host"
codesign --force --sign - "$APP_DIR/Contents/MacOS/updater"
codesign --force --deep --sign - "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"
echo "codesign verify: ok"

# --- verify archs on the real artifact -------------------------------------

echo "== file =="
file "$APP_DIR/Contents/MacOS/Tidespeed" \
     "$APP_DIR/Contents/Frameworks/libgopeed.dylib" \
     "$APP_DIR/Contents/MacOS/host" \
     "$APP_DIR/Contents/MacOS/updater"
echo "== lipo -archs =="
check_arch "$APP_DIR/Contents/MacOS/Tidespeed"
check_arch "$APP_DIR/Contents/Frameworks/libgopeed.dylib"
check_arch "$APP_DIR/Contents/MacOS/host"
check_arch "$APP_DIR/Contents/MacOS/updater"

# --- DMG -------------------------------------------------------------------

case "$CHANNEL" in
  arm64) dmg_name="Tidespeed-v$VERSION-macos-arm64.dmg" ;;
  amd64) dmg_name="Tidespeed-v$VERSION-macos-amd64.dmg" ;;
  universal) dmg_name="Tidespeed-v$VERSION-macos.dmg" ;;
esac
DMG_PATH="$DIST_DIR/$dmg_name"
rm -f "$DMG_PATH"

if command -v appdmg >/dev/null 2>&1; then
  echo "== creating DMG with appdmg: $dmg_name =="
  appdmg_json="$DIST_DIR/.appdmg.json"
  cat > "$appdmg_json" <<EOF
{
  "title": "Tidespeed",
  "icon": "$APP_DIR/Contents/Resources/AppIcon.icns",
  "contents": [
    { "x": 448, "y": 344, "type": "link", "path": "/Applications" },
    { "x": 192, "y": 344, "type": "file", "path": "$APP_DIR" }
  ]
}
EOF
  appdmg "$appdmg_json" "$DMG_PATH"
  rm -f "$appdmg_json"
else
  echo "== appdmg not found, creating DMG with hdiutil: $dmg_name =="
  dmg_stage="$(mktemp -d)/dmg"
  mkdir -p "$dmg_stage"
  cp -R "$APP_DIR" "$dmg_stage/"
  ln -s /Applications "$dmg_stage/Applications"
  hdiutil create -volname "Tidespeed" -srcfolder "$dmg_stage" \
    -ov -format UDZO "$DMG_PATH"
  rm -rf "$(dirname "$dmg_stage")"
fi

echo "== done =="
ls -lh "$DMG_PATH"
shasum -a 256 "$DMG_PATH"
