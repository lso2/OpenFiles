#!/bin/bash
# bundle.sh
# Builds a universal release of OpenFiles and assembles a signed OpenFiles.app in the project folder, beside the app folder.
# Exists to turn SwiftPM's bare executable into a signed .app bundle outside the source folder.
# Globals: ROOT, PROJECT, APP, IDENTITY, BIN_DIR, LSREGISTER
# Notes: docs/notes/app/scripts/bundle.sh.md
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$(cd "$ROOT/.." && pwd)"
APP="$PROJECT/OpenFiles.app"
# The first Apple Development certificate in the keychain, or "-" (ad hoc) on a Mac with none.
IDENTITY="$(security find-identity -v -p codesigning | sed -n '/"Apple Development: /{s/.*"\(Apple Development: [^"]*\)".*/\1/p;q;}')"
IDENTITY="${IDENTITY:--}"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

# One binary for Apple silicon and for the 2019 and 2020 Intel Macs that run macOS 26.
swift build -c release --arch arm64 --arch x86_64 --package-path "$ROOT"
BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --package-path "$ROOT" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/OpenFiles" "$APP/Contents/MacOS/OpenFiles"
# Debug map entries in the symbol table have the build folder's absolute paths. They are stripped from the bundle's copy.
strip -S "$APP/Contents/MacOS/OpenFiles"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$ROOT/Resources/QuickPaneLogo.png" "$ROOT/Resources/QuickPaneLogo@2x.png" "$APP/Contents/Resources/"
# The license, and Resources/THIRD-PARTY.txt when there is one, are included in every built copy.
cp "$ROOT/LICENSE" "$APP/Contents/Resources/LICENSE"
if [[ -f "$ROOT/Resources/THIRD-PARTY.txt" ]]; then cp "$ROOT/Resources/THIRD-PARTY.txt" "$APP/Contents/Resources/"; fi

# With a stable identity, macOS folder permission grants are still valid after a rebuild.
echo "Signing with: $IDENTITY"
codesign --force --timestamp=none --sign "$IDENTITY" "$APP"
codesign --verify --verbose=1 "$APP"
# Folders and Show in Finder reach OpenFiles by bundle ID, which Launch Services resolves to a registered copy.
"$LSREGISTER" -f "$APP"
echo "Built $APP"
