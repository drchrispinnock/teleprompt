#!/bin/sh
# Builds, notarizes and publishes a release on GitHub, with the appcast Sparkle reads for updates.
#
#   ./scripts/release.sh [--dry-run] <version> [notes.md]
#
# --dry-run does everything except publish, and allows uncommitted or unpushed changes.
# Without a notes file, GitHub writes the notes from the commits since the last release.
set -eu
cd "$(dirname "$0")/.."

REPO=drchrispinnock/teleprompt
SPARKLE_ACCOUNT=teleprompter
# Installed copies only accept updates signed with this key, so never change it casually.
export SPARKLE_PUBLIC_KEY="OavX2qa65Snxvc8cqYPT53dP+CGU9esIJoOa2OLcPJk="
export SPARKLE_FEED_URL="https://github.com/$REPO/releases/latest/download/appcast.xml"
export SIGN_IDENTITY="${SIGN_IDENTITY:-Developer ID Application: Christopher Pinnock (CP8YGC8C4P)}"
export NOTARY_PROFILE="${NOTARY_PROFILE:-teleprompter}"
SPARKLE_BIN=.build/artifacts/sparkle/Sparkle/bin

die() { echo "error: $*" >&2; exit 1; }

DRY_RUN=
if [ "${1:-}" = "--dry-run" ]; then DRY_RUN=1; shift; fi
[ $# -ge 1 ] && [ $# -le 2 ] || die "usage: $0 [--dry-run] <version> [notes.md]"
VERSION=$1
NOTES=${2:-}
echo "$VERSION" | grep -Eqx '[0-9]+(\.[0-9]+){1,2}' || die "version must look like 1.1 or 1.1.2"
[ -z "$NOTES" ] || [ -f "$NOTES" ] || die "no such notes file: $NOTES"
TAG=v$VERSION
BUILD=$(git rev-list --count HEAD)
export VERSION BUILD

# --- Checks, all before the slow build ---

if [ -z "$DRY_RUN" ]; then
    [ "$(git branch --show-current)" = main ] || die "not on main"
    [ -z "$(git status --porcelain)" ] || die "uncommitted changes; commit them first"
    git fetch -q origin main
    [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || die "main and origin/main differ; push or pull first"
    gh auth status >/dev/null 2>&1 || die "not logged in to GitHub; run: gh auth login"
fi

TAGS=$(git ls-remote --tags "https://github.com/$REPO" "refs/tags/$TAG") || die "can't read tags from GitHub"
[ -z "$TAGS" ] || die "$TAG already exists"

# Sparkle compares build numbers, not versions, so an equal or lower one would never be offered.
LIVE=$(curl -fsSL -m 30 "$SPARKLE_FEED_URL") || die "can't read the live appcast"
LIVE_BUILD=$(echo "$LIVE" | sed -n 's/.*<sparkle:version>\([0-9]*\)<.*/\1/p' | sort -n | tail -1)
[ -n "$LIVE_BUILD" ] || die "no build number in the live appcast"
[ "$BUILD" -gt "$LIVE_BUILD" ] || die "build $BUILD is not higher than the released build $LIVE_BUILD; commit something first"

security find-identity -v -p codesigning | grep -qF "$SIGN_IDENTITY" || die "signing identity not found: $SIGN_IDENTITY"
swift package resolve
[ "$("$SPARKLE_BIN/generate_keys" --account "$SPARKLE_ACCOUNT" -p)" = "$SPARKLE_PUBLIC_KEY" ] ||
    die "the Sparkle key in this Mac's Keychain doesn't match SPARKLE_PUBLIC_KEY"

# --- Build ---

./scripts/make-app.sh
spctl -a -vv build/Teleprompter.app

OUT=build/release-$VERSION
rm -rf "$OUT"
mkdir -p "$OUT"
cp "build/Teleprompter-$VERSION.zip" "$OUT/"
"$SPARKLE_BIN/generate_appcast" --account "$SPARKLE_ACCOUNT" \
    --download-url-prefix "https://github.com/$REPO/releases/download/$TAG/" "$OUT"
grep -q "<sparkle:version>$BUILD<" "$OUT/appcast.xml" || die "appcast doesn't list build $BUILD"
grep -q 'sparkle:edSignature=' "$OUT/appcast.xml" || die "appcast isn't signed"

if [ -n "$DRY_RUN" ]; then
    echo "Dry run: $VERSION (build $BUILD) is in $OUT; nothing was published."
    exit 0
fi

# --- Publish ---

if [ -n "$NOTES" ]; then set -- --notes-file "$NOTES"; else set -- --generate-notes; fi
gh release create "$TAG" "$OUT/Teleprompter-$VERSION.zip" "$OUT/appcast.xml" --repo "$REPO" \
    --target "$(git rev-parse HEAD)" --title "Teleprompter $VERSION" --latest "$@"

# GitHub can take a moment to point "latest" at the new release.
for _ in 1 2 3 4 5 6; do
    if curl -fsSL -m 30 "$SPARKLE_FEED_URL" 2>/dev/null | cmp -s - "$OUT/appcast.xml"; then
        echo "Published $TAG; the live update feed now offers it."
        exit 0
    fi
    sleep 5
done
die "$TAG was published, but the live feed doesn't show it yet; check $SPARKLE_FEED_URL"
