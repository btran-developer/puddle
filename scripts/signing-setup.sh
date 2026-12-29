#!/bin/bash
# Puts Puddle's certificate into the login keychain, from where nobody can take its key out again. Its owner runs it: macOS asks for passwords.
#
#   scripts/signing-setup.sh          says that it is there and works, or brings it from the folder that --new leaves
#   scripts/signing-setup.sh FILE     brings it from a backup of puddle.keychain-db, and asks for the password that was saved with it
#   scripts/signing-setup.sh --new    makes a new one, for somebody who never had one
#
# It deletes nothing of yours, and leaves trust settings and the list of keychains alone.
set -euo pipefail
stop() { echo "stopped: $1" >&2; exit 1; }
CERTIFICATE="$(source "$(dirname "$0")/ship.conf" && echo "$CERTIFICATE")"
# scripts/signing-test.sh names another one, because macOS treats a file with this name in its own way.
LOGIN="${PUDDLE_LOGIN_KEYCHAIN:-$HOME/Library/Keychains/login.keychain-db}"
DIR="$HOME/Library/Application Support/Puddle Signing"
OLD="$DIR/puddle.keychain-db"
[[ $# -le 1 ]] || stop "one file, or nothing"
[[ -f "$LOGIN" ]] || stop "there is no login keychain at $LOGIN"

umask 077
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
trap 'exit 1' INT TERM HUP

identity() { security find-identity -p codesigning "$1" | sed -nE "s/^ *[0-9]+\) ([0-9A-F]{40}) \"$CERTIFICATE\".*/\1/p" | sort -u; }
# A command for security from its input, so that no password is among the arguments that every program can read.
quietly() { security -i <<< "$1" > "$TMP/said" 2>&1 || true; }
plain() { [[ -n "$1" && "$1" != *[\"\\]* && "$1" != *$'\n'* ]]; }
word() { /usr/bin/openssl rand -hex 24; }

# How many private keys can be taken out of a keychain: 0x10 is "extractable".
loose() { security dump-keychain "$1" | grep -acE '^ +0x00000010 <uint32>=0x00000001' || true; }

# Brings $TMP/key.pem and $TMP/cert.pem in. -x: the key can be used, and never be taken out. -T: by codesign, once its owner allowed that.
# Not as one .p12 file: with that, macOS ignores -x and doesn't say so.
bring_in() {
  local before; before="$(loose "$LOGIN")"
  # It takes only this older way of writing a key.
  /usr/bin/openssl rsa -in "$TMP/key.pem" -out "$TMP/rsa-key.pem" 2> /dev/null
  security import "$TMP/rsa-key.pem" -k "$LOGIN" -t priv -f openssl -x -T /usr/bin/codesign > "$TMP/said" 2>&1 || { cat "$TMP/said" >&2; stop "the login keychain didn't take the key. Nothing has changed"; }
  rm -f "$TMP/key.pem" "$TMP/rsa-key.pem"
  security import "$TMP/cert.pem" -k "$LOGIN" >> "$TMP/said" 2>&1 || true
  [[ "$(identity "$LOGIN")" == "$1" ]] || { cat "$TMP/said" >&2; stop "the certificate didn't arrive in the login keychain"; }
  [[ "$(loose "$LOGIN")" == "$before" ]] || stop "the certificate is in the login keychain, but its key could be copied from there. Delete both in Keychain Access, and keep the old folder"
}

# A made-up program, signed and looked at.
prove() {
  local sum="$1" low
  low="$(tr A-F a-f <<< "$sum")"
  cp /usr/bin/true "$TMP/made-up"
  echo "Now it signs a made-up program. If macOS asks whether codesign may use the key, it wants the password of your Mac."
  codesign --force --identifier made.up --keychain "$LOGIN" --sign "$sum" "$TMP/made-up" 2> "$TMP/said" || { cat "$TMP/said" >&2; stop "the certificate is in the login keychain, but codesign couldn't use it. Run this again and allow it"; }
  codesign --verify --strict "$TMP/made-up" || stop "what it signed is broken"
  codesign -d -r- "$TMP/made-up" 2> /dev/null | grep -F "certificate leaf = H\"$low\"" > /dev/null || stop "it was signed with another certificate"
  echo "It works: \"$CERTIFICATE\", $sum"
}

there="$(identity "$LOGIN")"
[[ "$there" != *$'\n'* ]] || stop "the login keychain has more than one \"$CERTIFICATE\". Look at them in Keychain Access"
if [[ -n "$there" ]]; then
  echo "The certificate is in the login keychain already. Nothing changes."
  prove "$there"
  exit
fi

if [[ "${1:-}" == --new ]]; then
  [[ ! -e "$DIR" ]] || stop "there is one in $DIR. Without --new it is moved"
  cat > "$TMP/cert.cnf" <<CONF
[req]
distinguished_name=dn
x509_extensions=ext
prompt=no
[dn]
CN=$CERTIFICATE
[ext]
basicConstraints=critical,CA:false
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,codeSigning
CONF
  word > "$TMP/password"
  /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$TMP/cert.cnf" -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2> /dev/null
  /usr/bin/openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -name "$CERTIFICATE" -passout "file:$TMP/password" -out "$TMP/identity.p12"
  password="$(cat "$TMP/password")"
  # The pair for the backup: a keychain, and its password.
  quietly "create-keychain -p \"$password\" \"$TMP/puddle.keychain-db\""
  quietly "import \"$TMP/identity.p12\" -k \"$TMP/puddle.keychain-db\" -f pkcs12 -P \"$password\" -T /usr/bin/codesign"
  sum="$(identity "$TMP/puddle.keychain-db")"
  [[ "$sum" =~ ^[0-9A-F]{40}$ ]] || { cat "$TMP/said" >&2; stop "no certificate was made"; }
  security lock-keychain "$TMP/puddle.keychain-db"
  mkdir -p "$DIR"
  mv "$TMP/puddle.keychain-db" "$TMP/password" "$DIR/"
  bring_in "$sum"
  prove "$sum"
else
  from="${1:-$OLD}"
  if [[ ! -f "$from" ]]; then
    [[ $# -eq 0 ]] || stop "there is no file $from"
    echo "There is no certificate on this Mac yet." >&2
    echo "With a backup:  scripts/signing-setup.sh FILE, with the saved puddle.keychain-db" >&2
    echo "Never had one:  scripts/signing-setup.sh --new. Whoever has an Puddle signed with another one must allow its folders again" >&2
    exit 1
  fi
  if [[ $# -eq 0 ]]; then password="$(cat "$DIR/password")"
  else read -r -s -p "The password that was saved with it (it doesn't show): " password || true; echo; fi
  plain "$password" || stop "this can't be its password"
  # Only a copy is opened, and the one that is the backup stays as it is.
  copy="$TMP/copy.keychain-db"
  cp "$from" "$copy"; chmod 600 "$copy"
  quietly "unlock-keychain -p \"$password\" \"$copy\""
  sum="$(identity "$copy")"
  [[ "$sum" =~ ^[0-9A-F]{40}$ ]] || stop "there is no single \"$CERTIFICATE\" in $from"
  # macOS asks for the copy's password when the key goes out, so the copy gets one that a person can type.
  quietly "set-keychain-password -o \"$password\" -p puddle \"$copy\""
  quietly "lock-keychain \"$copy\""
  security unlock-keychain -p puddle "$copy" 2> /dev/null || stop "the password doesn't fit $from"
  echo "macOS asks whether \"security\" may export the key. Type  puddle  as the password, and click Allow."
  once="$(word)"
  quietly "export -k \"$copy\" -t identities -f pkcs12 -P \"$once\" -o \"$TMP/identity.p12\""
  security lock-keychain "$copy" || true
  [[ -s "$TMP/identity.p12" ]] || { cat "$TMP/said" >&2; stop "the key didn't come out. Nothing has changed"; }
  echo "$once" > "$TMP/once"
  /usr/bin/openssl pkcs12 -in "$TMP/identity.p12" -passin "file:$TMP/once" -nodes -nocerts -out "$TMP/key.pem" 2> /dev/null
  /usr/bin/openssl pkcs12 -in "$TMP/identity.p12" -passin "file:$TMP/once" -nokeys 2> /dev/null | /usr/bin/openssl x509 -out "$TMP/cert.pem"
  rm -f "$TMP/identity.p12"
  bring_in "$sum"
  prove "$sum"
fi

if [[ -d "$DIR" ]]; then
  cat <<LEFT

The certificate works. What is left is a backup, for the day this Mac is lost:
1. If Puddle has no key for updates yet: scripts/ship.sh --make-key. You can ignore what it says about files and Info.plist.
2. Put that key beside the certificate:
   .build/artifacts/sparkle/Sparkle/bin/generate_keys --account puddle -x "$DIR/update-key"
3. Attach the three files of this folder to one entry in your password manager, called "Puddle signing keys":
   $DIR
     update-key           signs updates. It needs no password
     puddle.keychain-db   the certificate that signs the app
     password             opens puddle.keychain-db. It isn't the password of your Mac
   In one that can't hold files, such as Apple's Passwords: paste the text of update-key and of password into two entries, and copy puddle.keychain-db to iCloud Drive.
4. Look that all three are there. Then move the folder to the Trash, and empty it: as long as it is there, any program can copy the keys.
   This Mac goes on with its own copies in the login keychain.
LEFT
fi
