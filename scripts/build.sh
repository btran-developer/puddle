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
cp scripts/Info.plist "$APP/Contents/Info.plist"
# Everything that keeps a test copy apart follows from this one line. See TestCopy.swift.
if [[ -n "$TEST" ]]; then plutil -replace CFBundleIdentifier -string dev.btran.puddle.test "$APP/Contents/Info.plist"; fi
cp assets/Puddle.icns "$APP/Contents/Resources/"
# No certificate yet, so macOS asks again for the Desktop after each build.
codesign --force --sign - --identifier dev.btran.puddle.command "$APP/Contents/Helpers/puddle"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
"$APP/Contents/MacOS/Puddle" --check
echo "built $APP"
