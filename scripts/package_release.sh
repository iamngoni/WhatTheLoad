#!/bin/bash
# Build, sign and notarize the app, then produce the Sparkle ZIP, appcast, DMG
# and Homebrew cask in dist/. Credentials come from the login keychain:
#   NOTARY_KEYCHAIN_PROFILE  a `xcrun notarytool store-credentials` profile
#   Sparkle private key      created once with Sparkle's `generate_keys`
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_DIR"

: "${NOTARY_KEYCHAIN_PROFILE:?NOTARY_KEYCHAIN_PROFILE is required (see README.md)}"
notary_args=(--keychain-profile "$NOTARY_KEYCHAIN_PROFILE" --wait)

VERSION="$(tr -d '[:space:]' < VERSION)"
TAG="v$VERSION"
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "VERSION must contain three numeric components." >&2
  exit 2
fi
PROJECT="WhatTheLoad.xcodeproj/project.pbxproj"
mismatched="$(grep -E '(MARKETING|CURRENT_PROJECT)_VERSION = ' "$PROJECT" | grep -Fv "= $VERSION;" || true)"
if [[ -n "$mismatched" ]]; then
  echo "The Xcode project version does not match VERSION $VERSION." >&2
  exit 2
fi

SIGNING_IDENTITY="${CODE_SIGN_IDENTITY:-$(security find-identity -v -p codesigning \
  | sed -n 's/^ *[0-9][0-9]*) [0-9A-F]\{40\} "\(Developer ID Application: .*\)"$/\1/p' | head -n 1)}"
: "${SIGNING_IDENTITY:?No Developer ID Application identity in the keychain}"

REPO_URL="https://github.com/iamngoni/WhatTheLoad"
FEED_URL="$REPO_URL/releases/latest/download/appcast.xml"
# The trailing slash matters: generate_appcast resolves file names against it.
DOWNLOAD_PREFIX="$REPO_URL/releases/download/$TAG/"

DERIVED="$REPO_DIR/build/release"
SPARKLE_BIN="$DERIVED/SourcePackages/artifacts/sparkle/Sparkle/bin"
DIST="$REPO_DIR/dist"
APP="$DIST/WhatTheLoad.app"
ZIP="$DIST/WhatTheLoad-$VERSION.zip"
DMG="$DIST/WhatTheLoad-$VERSION.dmg"

work="$(mktemp -d "${TMPDIR:-/tmp}/wtl-release.XXXXXX")"
trap 'rm -rf "$work"' EXIT

rm -rf "$DIST"
mkdir -p "$DIST"

xcodebuild -quiet -project WhatTheLoad.xcodeproj -scheme WhatTheLoad \
  -derivedDataPath "$DERIVED" -resolvePackageDependencies
SPARKLE_PUBLIC_ED_KEY="$("$SPARKLE_BIN/generate_keys" -p)" || {
  echo "No Sparkle key in the login keychain. Run $SPARKLE_BIN/generate_keys once." >&2
  exit 2
}

xcodebuild -quiet -project WhatTheLoad.xcodeproj -scheme WhatTheLoad \
  -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO \
  SPARKLE_FEED_URL="$FEED_URL" \
  SPARKLE_PUBLIC_ED_KEY="$SPARKLE_PUBLIC_ED_KEY" \
  build
ditto "$DERIVED/Build/Products/Release/WhatTheLoad.app" "$APP"

info() { /usr/libexec/PlistBuddy -c "Print :$1" "$APP/Contents/Info.plist"; }
[[ "$(info CFBundleShortVersionString)" == "$VERSION" ]]
[[ "$(info CFBundleVersion)" == "$VERSION" ]]
[[ "$(info SUFeedURL)" == "$FEED_URL" ]]
[[ "$(info SUPublicEDKey)" == "$SPARKLE_PUBLIC_ED_KEY" ]]

# Nested code is signed from the inside out; Sparkle's helpers first.
sign() { codesign --force --options runtime --timestamp --sign "$SIGNING_IDENTITY" "$@"; }
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
sign "$SPARKLE/Versions/B/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$SPARKLE/Versions/B/XPCServices/Downloader.xpc"
sign "$SPARKLE/Versions/B/Autoupdate"
sign "$SPARKLE/Versions/B/Updater.app"
for framework in "$APP"/Contents/Frameworks/*.framework; do sign "$framework"; done
sign --entitlements Packaging/WhatTheLoad.entitlements "$APP"
codesign --verify --deep --strict "$APP"

ditto -c -k --sequesterRsrc --keepParent "$APP" "$work/upload.zip"
xcrun notarytool submit "$work/upload.zip" "${notary_args[@]}"
xcrun stapler staple "$APP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

mkdir "$work/dmg" "$work/appcast"
ditto "$APP" "$work/dmg/WhatTheLoad.app"
ln -s /Applications "$work/dmg/Applications"
hdiutil create -quiet -volname "WhatTheLoad" -srcfolder "$work/dmg" -format UDZO -ov "$DMG"
codesign --force --timestamp --sign "$SIGNING_IDENTITY" "$DMG"
xcrun notarytool submit "$DMG" "${notary_args[@]}"
xcrun stapler staple "$DMG"

cp "$ZIP" "$work/appcast/"
"$SPARKLE_BIN/generate_appcast" \
  --download-url-prefix "$DOWNLOAD_PREFIX" --link "$REPO_URL" "$work/appcast"
cp "$work/appcast/appcast.xml" "$DIST/appcast.xml"
grep -Fq "url=\"${DOWNLOAD_PREFIX}WhatTheLoad-$VERSION.zip\"" "$DIST/appcast.xml"
grep -Fq 'sparkle:edSignature=' "$DIST/appcast.xml"

sha256="$(shasum -a 256 "$DMG" | awk '{print $1}')"
sed -e "s/__VERSION__/$VERSION/g" -e "s/__SHA256__/$sha256/g" \
  Packaging/Casks/whattheload.rb.template > "$DIST/whattheload.rb"

xcrun stapler validate "$APP"
xcrun stapler validate "$DMG"
spctl --assess --type execute --verbose=2 "$APP"
spctl --assess --type open --context context:primary-signature --verbose=2 "$DMG"
echo "Release artifacts are ready in $DIST"
