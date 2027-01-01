#!/bin/bash
# Package the tagged commit on this Mac and publish it as a GitHub release.
# Installed copies pick it up from the release's appcast.xml.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_DIR"

: "${NOTARY_KEYCHAIN_PROFILE:?NOTARY_KEYCHAIN_PROFILE is required (see README.md)}"
VERSION="$(tr -d '[:space:]' < VERSION)"
TAG="v$VERSION"

if [[ -n "$(git status --porcelain)" ]]; then
  echo "The working tree has uncommitted changes; release only committed source." >&2
  exit 2
fi
if ! git tag --points-at HEAD | grep -Fxq "$TAG"; then
  echo "HEAD is not tagged $TAG. Tag the merge commit on master first." >&2
  exit 2
fi
if [[ "$(git ls-remote --tags origin "refs/tags/$TAG" | awk '{print $1}')" != "$(git rev-parse "$TAG")" ]]; then
  echo "Push $TAG to origin before publishing." >&2
  exit 2
fi
if gh release view "$TAG" >/dev/null 2>&1; then
  echo "Release $TAG already exists." >&2
  exit 2
fi

# Tests and packaging use separate build folders, so they run side by side.
# Nothing is published unless both succeed.
mkdir -p build
xcodebuild -project WhatTheLoad.xcodeproj -scheme WhatTheLoad \
  -destination 'platform=macOS' -derivedDataPath build/dd \
  -only-testing:WhatTheLoadTests test > build/test.log 2>&1 &
tests=$!
package_status=0
./scripts/package_release.sh || package_status=$?
if ! wait "$tests"; then
  tail -n 40 build/test.log >&2
  echo "Tests failed; nothing was published." >&2
  exit 1
fi
[[ "$package_status" == 0 ]] || exit "$package_status"

gh release create "$TAG" \
  "dist/WhatTheLoad-$VERSION.dmg" \
  "dist/WhatTheLoad-$VERSION.zip" \
  dist/appcast.xml \
  dist/whattheload.rb \
  --verify-tag \
  --generate-notes \
  --title "WhatTheLoad $VERSION"
