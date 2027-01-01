#!/bin/bash
# Builds dist/NAME/Puddle.app and checks it. Everything made here stays inside this folder.
#
#   scripts/build.sh              dist/current/Puddle.app
#   scripts/build.sh --name idea  dist/idea/Puddle.app, to keep a test version beside it
#   scripts/build.sh --test       dist/test/Puddle.app, which keeps everything in dist/test/data and shares nothing with your own Puddle
source "$(dirname "$0")/env.sh"
NAME=current
TEST=
while [[ $# -gt 0 ]]; do
  case "$1" in
    --name) NAME="${2:?--name needs a name}"; shift ;;
    --test) TEST=1 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done
if [[ -n "$TEST" ]]; then NAME=test; elif [[ "$NAME" == test ]]; then echo "dist/test is for --test" >&2; exit 2; fi
if [[ ! "$NAME" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then echo "a name has only letters, digits, dots, dashes and underscores" >&2; exit 2; fi

for product in Puddle PuddleCommand; do swift build -c release --product "$product" "${SWIFT_FLAGS[@]}"; done
BIN="$(swift build -c release --show-bin-path "${SWIFT_FLAGS[@]}" 2>/dev/null)"
APP="dist/$NAME/Puddle.app"
if pgrep -f "$PWD/$APP/Contents/MacOS/Puddle" >/dev/null; then echo "$APP is running. Quit it first." >&2; exit 1; fi
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Helpers" "$APP/Contents/Resources"
cp "$BIN/Puddle" "$APP/Contents/MacOS/Puddle"
cp "$BIN/PuddleCommand" "$APP/Contents/Helpers/puddle"
# Their notes for debugging name the folders they were built in, and with them whoever built them.
strip -S "$APP/Contents/MacOS/Puddle" "$APP/Contents/Helpers/puddle"
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
mkdir "$APP/Contents/Frameworks"
ditto .build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework "$SPARKLE"
# Only sandboxed apps need these.
rm -rf "$SPARKLE/XPCServices" "$SPARKLE/Versions/B/XPCServices"
cp .build/checkouts/Sparkle/LICENSE "$APP/Contents/Resources/Sparkle-License.txt"
PLIST="$APP/Contents/Info.plist"
cp scripts/Info.plist "$PLIST"
# Updates go by this number, so it has to grow with every version.
plutil -replace CFBundleVersion -string "$(plutil -extract CFBundleShortVersionString raw "$PLIST")" "$PLIST"
# So that About Puddle can tell apart builds of the same version. A folder without git has no commit.
plutil -insert PuddleMade -date "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$PLIST"
if commit="$(git rev-parse --short=7 HEAD 2>/dev/null)"; then
  plutil -insert PuddleCommit -string "$commit" "$PLIST"
  if [[ -n "$(git status --porcelain)" ]]; then plutil -insert PuddleHasChanges -bool YES "$PLIST"; fi
fi
# Everything that keeps a test copy apart follows from this one line. See TestCopy.swift.
if [[ -n "$TEST" ]]; then plutil -replace CFBundleIdentifier -string dev.btran.puddle.test "$PLIST"
# Only a version made to be shared knows where to look for the next one, so that your own build is never replaced. scripts/ship.sh sets both.
elif [[ -n "${PUDDLE_FEED:-}" ]]; then
  plutil -insert SUFeedURL -string "$PUDDLE_FEED" "$PLIST"
  plutil -insert SUPublicEDKey -string "$PUDDLE_PUBLIC_KEY" "$PLIST"
fi
cp assets/Puddle.icns "$APP/Contents/Resources/"
cp docs/manual.md "$APP/Contents/Resources/Manual.md"
scripts/sign.sh "$APP"
codesign --verify --deep --strict "$APP"
"$APP/Contents/MacOS/Puddle" --check
"$APP/Contents/Helpers/puddle" manual | diff -q docs/manual.md - >/dev/null || { echo "puddle manual doesn't print docs/manual.md" >&2; exit 1; }
echo "built $APP"
