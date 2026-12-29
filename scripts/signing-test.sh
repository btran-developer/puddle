#!/bin/bash
# Tries scripts/signing-setup.sh and scripts/sign.sh with macOS's real tools, in a made-up home with throwaway keychains and certificates.
# Never sees a real certificate, never changes the list of keychains, and shows no dialog: what a person would allow is allowed beforehand.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
real="$HOME" lists="$(security list-keychains; security default-keychain)"
export HOME="$T/home" TMPDIR="$T/tmp"; unset XDG_CONFIG_HOME
mkdir -p "$HOME/Library/Keychains" "$HOME/Library/Preferences" "$TMPDIR" "$T/bin"
export LOGIN="$HOME/Library/Keychains/made-up.keychain-db"; export PUDDLE_LOGIN_KEYCHAIN="$LOGIN"
DIR="$HOME/Library/Application Support/Puddle Signing"

# macOS's own, with two additions: every command is noted, and a key that comes into the login keychain may be used by codesign without a question.
cat > "$T/bin/security" <<'S'
#!/bin/bash
echo "$*" >> "$T/arguments"
# Should macOS ask after all, this ends it, and the dialog with it.
security() { perl -e 'alarm 20; exec @ARGV' /usr/bin/security "$@"; }
allow() { security set-key-partition-list -S apple-tool:,apple: -s "$LOGIN" <<< login > /dev/null 2>&1 && touch "$T/allowed"; }
if [[ "$1" == import && "$*" == *rsa-key.pem*"$LOGIN"* ]]; then security "$@" && allow; exit; fi
if [[ "$1" != -i ]]; then security "$@"; exit; fi
line="$(cat)"
if [[ "$line" == export* && -n "${FAKE_NO:-}" ]]; then echo "User canceled the operation."; exit 1; fi
security -i <<< "$line"
S
# Without a yes from before, macOS would ask on the screen. Then this fails instead.
cat > "$T/bin/codesign" <<'S'
#!/bin/bash
if [[ "$*" == *"$LOGIN"* && ( ! -f "$T/allowed" || -n "${FAKE_NO:-}" ) ]]; then echo "errSecInternalComponent" >&2; exit 1; fi
exec /usr/bin/codesign "$@"
S
chmod +x "$T/bin/"*
export T PATH="$T/bin:$PATH"

login() {
  rm -f "$LOGIN" "$T/allowed"
  /usr/bin/security create-keychain -p login "$LOGIN"
  /usr/bin/security default-keychain -d user -s "$LOGIN"; /usr/bin/security list-keychains -d user -s "$LOGIN"
}
# As Puddle's first signing-setup.sh made it, but security may take the key out without a question.
older() {
  local at="$1" name="$2"; mkdir -p "$at"
  /usr/bin/openssl rand -hex 24 > "$at/password"
  printf '[req]\ndistinguished_name=dn\nx509_extensions=ext\nprompt=no\n[dn]\nCN=%s\n[ext]\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=critical,codeSigning\n' "$name" > "$T/cnf"
  /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 30 -config "$T/cnf" -keyout "$T/key" -out "$T/cert" 2> /dev/null
  /usr/bin/openssl pkcs12 -export -inkey "$T/key" -in "$T/cert" -name "$name" -passout "file:$at/password" -out "$T/older.p12"
  /usr/bin/security create-keychain -p "$(cat "$at/password")" "$at/puddle.keychain-db"
  /usr/bin/security import "$T/older.p12" -k "$at/puddle.keychain-db" -P "$(cat "$at/password")" -T /usr/bin/codesign -T /usr/bin/security > /dev/null
  /usr/bin/security set-key-partition-list -S apple-tool:,apple: -s "$at/puddle.keychain-db" < "$at/password" > /dev/null 2>&1
}
loose() { /usr/bin/security dump-keychain "$1" | grep -acE "^ +0x00000010 <uint32>=0x00000001" || true; }
sum() { /usr/bin/security find-identity -p codesigning "$1" | grep -oE '[0-9A-F]{40}' | sort -u; }

made=0 wrong=0
ok() { made=$((made + 1)); if eval "$2"; then echo "ok    $1"; else echo "FAIL  $1"; wrong=$((wrong + 1)); sed 's/^/      /' "$T/said"; fi; }
setup() { status=0; "$here/signing-setup.sh" "$@" > "$T/said" 2>&1 || status=$?; }
says() { grep -qF -- "$1" "$T/said"; }
sign() { status=0; cp /usr/bin/true "$T/made"; "$here/sign.sh" "$T/made" > "$T/said" 2>&1 || status=$?; }
by() { /usr/bin/codesign -d -r- "$T/made" 2> /dev/null | grep -F "certificate leaf = H\"$(tr A-F a-f <<< "$1")\"" > /dev/null; }
adhoc() { /usr/bin/codesign -dvv "$T/made" 2>&1 | grep -F "Signature=adhoc" > /dev/null; }
clean() { [[ -z "$(ls -A "$TMPDIR")" ]]; }

login
sign; ok "without any certificate it is signed ad hoc" '[[ $status -eq 0 ]] && adhoc'
setup < /dev/null; ok "and none is made unasked" '[[ $status -ne 0 && -z "$(sum "$LOGIN")" && ! -e "$DIR" ]] && says "--new"'

older "$DIR" "Puddle Local Signing"; mine="$(sum "$DIR/puddle.keychain-db")"; secret="$(cat "$DIR/password")"; whole="$(shasum "$DIR/puddle.keychain-db")"
sign; ok "until it is moved, the old place still signs" '[[ $status -eq 0 ]] && by "$mine"'
FAKE_NO=1 setup < /dev/null; ok "a no to taking the key out changes nothing" '[[ $status -ne 0 && -z "$(sum "$LOGIN")" ]] && clean'
: > "$T/arguments"
setup < /dev/null; ok "it moves the same certificate" '[[ $status -eq 0 && "$(sum "$LOGIN")" == "$mine" ]] && says "It works"'
ok "the old folder stays as it was, and it says what is left to do" '[[ "$(shasum "$DIR/puddle.keychain-db")" == "$whole" ]] && says "Trash"'
ok "nothing is left on the way" 'clean'
ok "no password was among the arguments or on the screen" '! grep -F "$secret" "$T/arguments" "$T/said" > /dev/null && ! grep -E "^export" "$T/arguments" > /dev/null'
# Not by trying to export it: whatever the answer, macOS could ask on the screen first.
ok "the key can't be taken out again, as it could at its old place" '[[ "$(loose "$LOGIN")" == 0 && "$(loose "$DIR/puddle.keychain-db")" == 1 ]]'
setup < /dev/null; ok "a second time it only says that it works" '[[ $status -eq 0 && "$(sum "$LOGIN")" == "$mine" ]] && says "already"'
setup --new < /dev/null; ok "and --new makes no other" '[[ $status -eq 0 && "$(sum "$LOGIN")" == "$mine" ]] && says "already"'
mv "$DIR" "$T/backup"
sign; ok "then the login keychain signs, without the old folder" '[[ $status -eq 0 ]] && by "$mine"'
FAKE_NO=1 sign; ok "a no to codesign is never answered with an ad hoc signature" '[[ $status -ne 0 ]] && ! says "ad hoc"'

login
setup "$T/backup/puddle.keychain-db" <<< wrong; ok "a wrong password for a backup is refused" '[[ $status -ne 0 && -z "$(sum "$LOGIN")" ]] && clean'
setup "$T/backup/puddle.keychain-db" < "$T/backup/password"; ok "a backup brings the same one to another Mac" '[[ $status -eq 0 && "$(sum "$LOGIN")" == "$mine" ]] && clean'
login; older "$T/other" "Somebody Else"
setup "$T/other/puddle.keychain-db" < "$T/other/password"; ok "a certificate with another name is refused" '[[ $status -ne 0 && -z "$(sum "$LOGIN")" ]]'

setup --new < /dev/null; new="$(sum "$LOGIN" || true)"
ok "a new one is made when asked, with its pair for the backup" '[[ $status -eq 0 && -n "$new" && "$new" != "$mine" && "$(sum "$DIR/puddle.keychain-db")" == "$new" && -s "$DIR/password" ]] && says "password manager" && clean'
sign; ok "and it signs" '[[ $status -eq 0 ]] && by "$new"'
ok "the Mac's own list of keychains is as before" '[[ "$(HOME="$real" /usr/bin/security list-keychains; HOME="$real" /usr/bin/security default-keychain)" == "$lists" ]]'

echo "$made checks, $wrong failed"
[[ $wrong -eq 0 ]]
