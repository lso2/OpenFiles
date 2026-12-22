#!/bin/bash
# release.sh
# Makes the notarized OpenFiles.app.zip for a GitHub release from a Developer ID signed copy of the app.
# Exists to give downloads the team's signature and Apple's notarization, with no Open Anyway step.
# Globals: ROOT, PROJECT, IDENTITY, PROFILE, ENTITLEMENTS, ZIP, WORK, RESULT, SUBMISSION
# Notes: docs/notes/app/scripts/release.sh.md
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$(cd "$ROOT/.." && pwd)"
# The first Developer ID Application certificate in the keychain.
IDENTITY="$(security find-identity -v -p codesigning | sed -n '/"Developer ID Application: /{s/.*"\(Developer ID Application: [^"]*\)".*/\1/p;q;}')"
# The notarytool keychain profile, saved once with xcrun notarytool store-credentials.
PROFILE="${OPENFILES_NOTARY_PROFILE:-OpenFiles-notary}"
ENTITLEMENTS="$ROOT/Resources/OpenFiles.entitlements"
ZIP="$PROJECT/OpenFiles.app.zip"

if [[ -z "$IDENTITY" ]]; then
    echo "security find-identity lists no Developer ID Application certificate."
    exit 1
fi
if [[ -e "$ZIP" ]]; then
    echo "$ZIP already exists."
    exit 1
fi

"$ROOT/scripts/bundle.sh"
WORK="$(mktemp -d)"
ditto --norsrc --noextattr "$PROJECT/OpenFiles.app" "$WORK/OpenFiles.app"
# Notarization needs the Hardened Runtime and a secure timestamp on the signature.
codesign --force --options runtime --timestamp --entitlements "$ENTITLEMENTS" --sign "$IDENTITY" "$WORK/OpenFiles.app"
codesign --verify --strict --verbose=1 "$WORK/OpenFiles.app"

ditto -c -k --norsrc --noextattr --keepParent "$WORK/OpenFiles.app" "$WORK/upload.zip"
RESULT="$(xcrun notarytool submit "$WORK/upload.zip" --keychain-profile "$PROFILE" --wait)"
echo "$RESULT"
SUBMISSION="$(echo "$RESULT" | sed -n 's/^ *id: //p' | head -1)"
if ! echo "$RESULT" | grep -q 'status: Accepted'; then
    echo "Notarization status is not Accepted. Apple's log: xcrun notarytool log $SUBMISSION --keychain-profile $PROFILE"
    exit 1
fi

# With the ticket stapled into the app, Gatekeeper accepts it with no network lookup.
xcrun stapler staple "$WORK/OpenFiles.app"
spctl --assess --type execute --verbose=2 "$WORK/OpenFiles.app"
# The download has no extended attributes from the Mac that built it.
ditto -c -k --norsrc --noextattr --keepParent "$WORK/OpenFiles.app" "$ZIP"
echo "Built $ZIP"
