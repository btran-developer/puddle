#!/bin/bash
# Signs the app with Puddle's own certificate, so that macOS recognises every build as the same app and keeps its folder permissions.
# It is in the login keychain, where scripts/signing-setup.sh puts it. Without one, the app is signed ad hoc.
set -euo pipefail
APP="$1"
CERTIFICATE="$(source "$(dirname "$0")/ship.conf" && echo "$CERTIFICATE")"
LOGIN="${PUDDLE_LOGIN_KEYCHAIN:-$HOME/Library/Keychains/login.keychain-db}"
# The pair for the backup. Until it is in the login keychain, that signs.
DIR="$HOME/Library/Application Support/Puddle Signing"
OLD="$DIR/puddle.keychain-db"

# From the inside out: a signature covers what is inside it.
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
PARTS=("$APP")
# The command for agents says who it is, because its own name says too little.
if [[ -f "$APP/Contents/Helpers/puddle" ]]; then PARTS=("$APP/Contents/Helpers/puddle" "${PARTS[@]}"); fi
if [[ -d "$SPARKLE" ]]; then PARTS=("$SPARKLE/Versions/B/Autoupdate" "$SPARKLE/Versions/B/Updater.app" "$SPARKLE" "${PARTS[@]}"); fi
sign() {
  local part name
  for part in "${PARTS[@]}"; do
    name=(); if [[ "$part" == */Helpers/puddle ]]; then name=(--identifier dev.btran.puddle.command); fi
    codesign --force ${name[@]+"${name[@]}"} "$@" "$part"
  done
}

# The certificate's SHA-1, or nothing.
identity() { [[ ! -f "$1" ]] || security find-identity -p codesigning "$1" | sed -nE "s/^ *[0-9]+\) ([0-9A-F]{40}) \"$CERTIFICATE\".*/\1/p" | sort -u; }

here="$(identity "$LOGIN")"
if [[ "$here" == *$'\n'* ]]; then echo "not signed: the login keychain has more than one \"$CERTIFICATE\"" >&2; exit 1; fi
if [[ -n "$here" ]]; then
  # When macOS asks and somebody says no, this fails: never ad hoc instead.
  sign --keychain "$LOGIN" --sign "$here"
  echo "signed with Puddle's certificate from the login keychain"
  exit
fi

if [[ ! -f "$OLD" ]]; then
  sign --sign -
  echo "signed ad hoc"
  exit
fi

security -i <<< "unlock-keychain -p \"$(cat "$DIR/password")\" \"$OLD\""
here="$(identity "$OLD")"
[[ -n "$here" ]] || { echo "not signed: no \"$CERTIFICATE\" in $OLD" >&2; exit 1; }

# codesign only finds identities in keychains on the search list. Rather than
# changing the user's list, give this one process a home folder with its own.
PRIVATE_HOME="$(mktemp -d)"
trap 'rm -rf "$PRIVATE_HOME"' EXIT
mkdir -p "$PRIVATE_HOME/Library/Preferences"
HOME="$PRIVATE_HOME" security list-keychains -d user -s "$OLD"
HOME="$PRIVATE_HOME" sign --keychain "$OLD" --sign "$here"
echo "signed with Puddle's certificate from its old place. scripts/signing-setup.sh moves it"
