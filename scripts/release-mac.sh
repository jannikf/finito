#!/bin/bash
#
# Build a signed, notarized release of Finito for Mac (the direct-download build).
#
#   scripts/release-mac.sh 1.0.0
#
# Produces dist/Finito-1.0.0.dmg and dist/Finito-1.0.0.zip, both notarized and stapled.
# The zip is what the built-in updater downloads.
#
# Needs XcodeGen, a "Developer ID Application" identity in the keychain, and notarization
# credentials, either as an App Store Connect API key:
#   NOTARY_KEY_PATH=/path/AuthKey_XXXX.p8  NOTARY_KEY_ID=XXXX  NOTARY_ISSUER_ID=uuid
# or as a saved notarytool profile (one-time setup, stored in the keychain):
#   xcrun notarytool store-credentials blink-notary --key AuthKey_XXXX.p8 --key-id XXXX --issuer uuid
#   NOTARY_PROFILE=blink-notary   (the default)
#
# SKIP_NOTARIZE=1 builds and signs without notarizing (for testing the pipeline).

set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:?usage: scripts/release-mac.sh <version>, e.g. 1.0.0}"
if ! [[ "$VERSION" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]]; then
    echo "Version must look like 1.0 or 1.0.0 (got \"$VERSION\")" >&2
    exit 1
fi
BUILD_NUMBER="${BUILD_NUMBER:-$(date -u +%Y%m%d%H%M)}"
TEAM="37GC6X887W"

if ! security find-identity -v -p codesigning | grep -q "\"Developer ID Application:.*($TEAM)\""; then
    echo "No \"Developer ID Application\" signing identity for team $TEAM in the keychain." >&2
    exit 1
fi

# The Developer ID provisioning profile carries the iCloud and push entitlements.
PROFILE="signing/Finito_Mac_Developer_ID.provisionprofile"
PROFILE_PLIST="$(security cms -D -i "$PROFILE")"
PROFILE_UUID="$(plutil -extract UUID raw - <<<"$PROFILE_PLIST")"
PROFILE_NAME="$(plutil -extract Name raw - <<<"$PROFILE_PLIST")"
for dir in "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles" "$HOME/Library/MobileDevice/Provisioning Profiles"; do
    mkdir -p "$dir"
    cp "$PROFILE" "$dir/$PROFILE_UUID.provisionprofile"
done

DIST="dist"
WORK="build/release"
DMG="$DIST/Finito-$VERSION.dmg"
ZIP="$DIST/Finito-$VERSION.zip"
rm -rf "$DIST" "$WORK"
mkdir -p "$DIST" "$WORK"

xcodegen generate --quiet

# 1. Build the Release-Direct configuration unsigned, then sign it with Developer ID: embed the
#    provisioning profile and sign with the hardened runtime and a secure timestamp.
IDENTITY="$(security find-identity -v -p codesigning | grep "\"Developer ID Application:.*($TEAM)\"" | head -1 | awk '{print $2}')"
xcodebuild build \
    -scheme FinitoMac -configuration Release-Direct \
    -destination 'generic/platform=macOS' \
    -derivedDataPath "$WORK/derived" \
    MARKETING_VERSION="$VERSION" CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
    CODE_SIGNING_ALLOWED=NO \
    | grep -E "error:|BUILD" || true
BUILT="$WORK/derived/Build/Products/Release-Direct/Finito.app"
test -d "$BUILT" || { echo "Build failed" >&2; exit 1; }
APP="$WORK/Finito.app"
ditto "$BUILT" "$APP"
cp "$PROFILE" "$APP/Contents/embedded.provisionprofile"

ENTITLEMENTS="$WORK/Finito.entitlements"
cp FinitoMac/FinitoMacDirect.entitlements "$ENTITLEMENTS"
/usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $TEAM.app.finito.Finito.mac" \
    -c "Add :com.apple.developer.team-identifier string $TEAM" "$ENTITLEMENTS"
# What's inside is signed first, the app last, as its signature covers theirs: the widget with
# its own entitlements (the App Sandbox and the shared app group).
for appex in "$APP"/Contents/PlugIns/*.appex; do
    [ -d "$appex" ] || continue
    codesign --force --options runtime --timestamp \
        --entitlements FinitoWidget/FinitoMacWidgetDirect.entitlements --sign "$IDENTITY" "$appex"
done
codesign --force --options runtime --timestamp --entitlements "$ENTITLEMENTS" --sign "$IDENTITY" "$APP"
codesign --verify --strict --deep --verbose=2 "$APP"
lipo -archs "$APP/Contents/MacOS/Finito"

# 2. Disk image with a drag-to-Applications link.
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/Finito.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -volname "Finito $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DMG"
codesign --force --timestamp --sign "$IDENTITY" "$DMG"

notarize() {
    if [ -n "${NOTARY_KEY_PATH:-}" ]; then
        xcrun notarytool submit "$1" --wait --timeout 30m \
            --key "$NOTARY_KEY_PATH" --key-id "${NOTARY_KEY_ID:?}" --issuer "${NOTARY_ISSUER_ID:?}"
    else
        xcrun notarytool submit "$1" --wait --timeout 30m --keychain-profile "${NOTARY_PROFILE:-blink-notary}"
    fi
}

if [ "${SKIP_NOTARIZE:-}" = "1" ]; then
    echo "SKIP_NOTARIZE=1: not notarized."
    ditto -c -k --keepParent "$APP" "$ZIP"
else
    # 3. Notarize the disk image. Apple's ticket covers the app inside it too, so stapling
    #    both lets the zip and the DMG open without a network check.
    echo "Notarizing (usually 1-5 minutes)..."
    OUT="$(notarize "$DMG" 2>&1)" || { echo "$OUT"; exit 1; }
    echo "$OUT"
    if ! grep -q "status: Accepted" <<<"$OUT"; then
        ID="$(grep -m1 -E '^\s*id:' <<<"$OUT" | awk '{print $2}')"
        echo "Notarization was not accepted. Log:" >&2
        if [ -n "${NOTARY_KEY_PATH:-}" ]; then
            xcrun notarytool log "$ID" --key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID" >&2 || true
        else
            xcrun notarytool log "$ID" --keychain-profile "${NOTARY_PROFILE:-blink-notary}" >&2 || true
        fi
        exit 1
    fi
    xcrun stapler staple "$DMG"
    xcrun stapler staple "$APP"
    ditto -c -k --keepParent "$APP" "$ZIP"

    spctl --assess --type execute --verbose=2 "$APP"
    spctl --assess --type open --context context:primary-signature --verbose=2 "$DMG"
fi

( cd "$DIST" && shasum -a 256 "$(basename "$DMG")" "$(basename "$ZIP")" > SHA256SUMS.txt )
echo ""
echo "Release $VERSION ready:"
ls -lh "$DIST"
