#!/bin/bash
# Build phase of the app and of the widget extension (project.yml, "Stamp build number"). Runs last before
# signing. A Release build that still carries the development build number 1 gets the date-time build number
# (scripts/build-number.sh) and the short commit hash in its Info.plist, so an archive made in Xcode
# (Product > Archive) never repeats a build number App Store Connect already has. The extension builds first
# and, with --share, leaves its number in $OBJROOT; the app takes it from there, so both carry the same one.
# Builds from scripts/release.sh and scripts/build-local-mac.sh pass their own numbers and are left alone;
# Debug builds keep 1.
set -euo pipefail

[ "${CONFIGURATION:-}" = "Release" ] || exit 0
[ "${CURRENT_PROJECT_VERSION:-}" = "1" ] || exit 0

PLIST="$TARGET_BUILD_DIR/$INFOPLIST_PATH"
SHARED="$OBJROOT/DaybookBuildNumber.txt"
if [ "${1:-}" = "--share" ]; then
    BUILD_NUMBER="$("$SRCROOT/scripts/build-number.sh")"
    printf '%s\n' "$BUILD_NUMBER" > "$SHARED"
elif [ -f "$SHARED" ]; then
    BUILD_NUMBER="$(cat "$SHARED")"
    rm -f "$SHARED"
else
    BUILD_NUMBER="$("$SRCROOT/scripts/build-number.sh")"
fi
COMMIT="$(git -C "$SRCROOT" rev-parse --short HEAD 2>/dev/null || true)"
if [ -n "$COMMIT" ] && [ -n "$(git -C "$SRCROOT" status --porcelain 2>/dev/null)" ]; then
    COMMIT="$COMMIT-dirty"
fi
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :DaybookCommit $COMMIT" "$PLIST"
echo "$PRODUCT_NAME build number $BUILD_NUMBER, commit ${COMMIT:-unknown}"
