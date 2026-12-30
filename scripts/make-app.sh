#!/bin/sh
# Builds a universal release binary, wraps it in build/Teleprompter.app (menu-bar-only) with
# Sparkle.framework embedded, and zips it. See README.md for the environment variables.
set -eu
cd "$(dirname "$0")/.."

VERSION=${VERSION:-1.0}
BUILD=${BUILD:-$(git rev-list --count HEAD)}
SIGN_IDENTITY=${SIGN_IDENTITY:--}
NOTARY_PROFILE=${NOTARY_PROFILE:-}
SPARKLE_FEED_URL=${SPARKLE_FEED_URL:-}
SPARKLE_PUBLIC_KEY=${SPARKLE_PUBLIC_KEY:-}

# ${VAR:+set} is "set" or empty, so this catches exactly one of the two being given.
if [ "${SPARKLE_FEED_URL:+set}" != "${SPARKLE_PUBLIC_KEY:+set}" ]; then
    echo "error: set both SPARKLE_FEED_URL and SPARKLE_PUBLIC_KEY, or neither" >&2
    exit 1
fi

if [ -n "$NOTARY_PROFILE" ] && [ "$SIGN_IDENTITY" = "-" ]; then
    echo "error: NOTARY_PROFILE needs SIGN_IDENTITY; Apple won't notarize an ad-hoc signed app" >&2
    exit 1
fi

set -- -c release --arch arm64 --arch x86_64
swift build "$@"
BIN=$(swift build "$@" --show-bin-path)
APP=build/Teleprompter.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"
cp "$BIN/Teleprompter" "$APP/Contents/MacOS/Teleprompter"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# ditto keeps the framework's internal symlinks, which its signature depends on.
ditto .build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework \
    "$APP/Contents/Frameworks/Sparkle.framework"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Teleprompter</string>
    <key>CFBundleDisplayName</key><string>Teleprompter</string>
    <key>CFBundleIdentifier</key><string>com.chrispinnock.teleprompter</string>
    <key>CFBundleExecutable</key><string>Teleprompter</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$BUILD</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

if [ -n "$SPARKLE_FEED_URL" ]; then
    plutil -insert SUFeedURL -string "$SPARKLE_FEED_URL" "$APP/Contents/Info.plist"
    plutil -insert SUPublicEDKey -string "$SPARKLE_PUBLIC_KEY" "$APP/Contents/Info.plist"
fi

sign() {
    if [ "$SIGN_IDENTITY" = "-" ]; then
        # No hardened runtime: its library validation would refuse to load an ad-hoc signed Sparkle.
        codesign --force --sign - "$@"
    else
        codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$@"
    fi
}

# Sign nested code first, working outwards.
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
sign --preserve-metadata=entitlements "$SPARKLE"/Versions/B/XPCServices/*.xpc
sign "$SPARKLE/Versions/B/Autoupdate"
sign "$SPARKLE/Versions/B/Updater.app"
sign "$SPARKLE"
sign "$APP"
codesign --verify --deep --strict "$APP"

ZIP="build/Teleprompter-$VERSION.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
if [ -n "$NOTARY_PROFILE" ]; then
    xcrun notarytool submit "$ZIP" --keychain-profile "$NOTARY_PROFILE" --wait
    # Fails, stopping the script, if Apple rejected the submission.
    xcrun stapler staple "$APP"
    # Zip again so the download contains the stapled ticket.
    rm -f "$ZIP"
    ditto -c -k --keepParent "$APP" "$ZIP"
fi
echo "Built $APP and $ZIP (version $VERSION, build $BUILD)"
