#!/bin/bash
# Updates a made-up old Puddle to a new one for real, with a feed on this Mac and a throwaway key. It then offers one made by a stranger, which has to be refused.
# The made-up ones are test copies, so they share nothing with your own Puddle. For about three minutes there is a second frog in the menu bar. No window opens.
source "$(dirname "$0")/env.sh"
stop() { echo "FAIL  $1" >&2; exit 1; }
port=8768 id=dev.btran.puddle.test
work="$PWD/dist/rehearsal" server=""
if lsof -nP -iTCP:$port -sTCP:LISTEN > /dev/null 2>&1; then stop "something else uses port $port"; fi
# Both have the settings of the test copy. By the program at the start of the line: pgrep -f also finds shells that only have the words in their text.
running() { ps -axo pid=,args= | awk -v at="$1" '{ pid = $1; sub(/^ *[0-9]+ /, "") } index($0, at) == 1 && /\/Contents\/MacOS\/Puddle/ { print pid }'; }
if [[ -n "$(running "$PWD/dist/test/")" ]]; then stop "the test copy in dist/test is running. Wait until its test is done"; fi
clear_settings() { defaults delete "$id" > /dev/null 2>&1 || true; rm -rf "$HOME/Library/Caches/$id" "$HOME/Library/HTTPStorages/$id"; }
finish() {
  if [[ -n "$server" ]]; then kill "$server" 2> /dev/null || true; fi
  for p in $(running "$work/"); do kill "$p" 2> /dev/null || true; done
  rm -rf "$work/keys"
  clear_settings
}
trap finish EXIT
rm -rf "$work"; mkdir -p "$work/keys"

cat > "$work/keys/make.swift" <<'S'
import CryptoKit
let k = Curve25519.Signing.PrivateKey()
print(k.rawRepresentation.base64EncodedString(), k.publicKey.rawRepresentation.base64EncodedString())
S
read -r good public < <(swift "$work/keys/make.swift")
read -r bad stranger < <(swift "$work/keys/make.swift")
printf %s "$good" > "$work/keys/good"; printf %s "$bad" > "$work/keys/bad"
# Python's own command looks up this Mac's name first, and macOS then asks about the local network.
cat > "$work/serve.py" <<'S'
import functools, http.server, socketserver, sys
socketserver.TCPServer.allow_reuse_address = True
handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=sys.argv[2])
socketserver.ThreadingTCPServer(("127.0.0.1", int(sys.argv[1])), handler).serve_forever()
S

PUDDLE_FEED="http://localhost:$port/appcast.xml" PUDDLE_PUBLIC_KEY="$public" scripts/build.sh --name rehearsal-build
# make FOLDER VERSION KEY
make() {
  local app="$work/$1/Puddle.app" plist
  mkdir -p "$work/$1"; ditto "$PWD/dist/rehearsal-build/Puddle.app" "$app"
  plist="$app/Contents/Info.plist"
  plutil -replace CFBundleIdentifier -string "$id" "$plist"
  plutil -replace CFBundleVersion -string "$2" "$plist"
  plutil -replace CFBundleShortVersionString -string "$2" "$plist"
  plutil -replace SUPublicEDKey -string "$3" "$plist"
  # The real feed is https. This one is not.
  plutil -replace NSAppTransportSecurity -json '{"NSAllowsLocalNetworking":true}' "$plist"
  scripts/sign.sh "$app"
}
version() { plutil -extract CFBundleVersion raw "$work/$1/Puddle.app/Contents/Info.plist" 2> /dev/null || true; }
# offer FOLDER KEY: puts that app in the feed, signed with that key
offer() {
  rm -rf "$work/feed"; mkdir -p "$work/feed"
  hdiutil create -quiet -volname "Puddle Rehearsal" -srcfolder "$work/$1/Puddle.app" -fs HFS+ -format UDZO "$work/feed/Puddle.dmg"
  .build/artifacts/sparkle/Sparkle/bin/generate_appcast --ed-key-file "$work/keys/$2" --download-url-prefix "http://localhost:$port/" "$work/feed"
  grep "sparkle:edSignature" "$work/feed/appcast.xml" > /dev/null || stop "the feed for $1 is not signed, so it proves nothing"
  : > "$work/server.log"
  python3 "$work/serve.py" $port "$work/feed" 2>> "$work/server.log" & server=$!
  for _ in $(seq 20); do nc -z 127.0.0.1 $port 2> /dev/null && return; sleep 0.5; done
  stop "the feed did not start"
}
close() { kill "$server"; wait "$server" 2> /dev/null || true; server=""; }
start() { local at="$1"; shift; open -n -g "$work/$at/Puddle.app" --args "$@"; }
quit() {
  # Quits as from its menu. A plain kill would leave no time to put the update in.
  osascript -l JavaScript -e "ObjC.import('AppKit'); for (const p of [$(running "$work/$1/" | paste -sd, -)]) \$.NSRunningApplication.runningApplicationWithProcessIdentifier(p).terminate" > /dev/null
  for _ in $(seq 20); do [[ -z "$(running "$work/$1/")" ]] && return; sleep 0.5; done
  stop "$1 didn't quit"
}
# waits SECONDS COMMAND...
waits() { local n="$1"; shift; for _ in $(seq "$n"); do if "$@"; then return 0; fi; sleep 1; done; return 1; }
fetched() { grep "GET /$1" "$work/server.log" > /dev/null; }
is_new() { [[ "$(version "$1")" == 9.0.0 ]]; }
is_settled() { ! ps -axo args= | grep "^[^ ]*/Autoupdate $id" > /dev/null; }
is_back() { is_new "$1" && [[ -n "$(running "$work/$1/")" ]]; }
says() { [[ "$(defaults read "$id" "$1" 2> /dev/null)" == "$2"* ]]; }
# How many windows it has, apart from the frog in the menu bar. macOS tells that without a permission.
cat > "$work/windows.swift" <<'S'
import CoreGraphics
import Foundation
let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
print(all.filter { "\($0["kCGWindowOwnerPID"] ?? "")" == CommandLine.arguments[1] && $0["kCGWindowLayer"] as? Int != 25 }.count)
S
windows() { swift "$work/windows.swift" "$(running "$work/$1/" | head -1)"; }
requirement() { codesign -d -r- "$work/$1/Puddle.app" 2> /dev/null; }

make new 9.0.0 "$public"; make old 0.0.1 "$public"; make eager 0.0.1 "$public"; make asked 0.0.1 "$public"; make guard 0.0.1 "$public"; make fake 9.0.0 "$stranger"
before="$(requirement old)"

clear_settings
echo "An old Puddle looks for an update"
offer new good; start old
waits 120 fetched Puddle.dmg || { cat "$work/server.log"; stop "it did not fetch the update in two minutes"; }
sleep 10
[[ "$(version old)" == 0.0.1 ]] || stop "it changed the app while that was in use"
quit old
waits 30 is_new old || stop "the update was not put in after quitting"
echo "ok    it fetched the new version by itself, and put it in after quitting"
codesign --verify --deep --strict "$work/old/Puddle.app" || stop "the updated app's signature is broken"
if codesign -dvv "$work/old/Puddle.app" 2>&1 | grep "Signature=adhoc" > /dev/null; then echo "LOOK: there is no certificate yet, so this can't show that macOS takes it for the same app"
else [[ -n "$before" && "$(requirement old)" == "$before" ]] || stop "macOS would take it for another app, and forget its permissions"; echo "ok    macOS knows it as the same app, so its permissions stay"; fi

clear_settings
echo "Another one restarts for it at once, as with the button"
start eager -restartsForUpdates YES
waits 120 is_back eager || stop "it didn't come back as the new version"
echo "ok    it came back by itself as the new version"
quit eager

clear_settings
echo "One that doesn't look by itself is asked, as with Check for Updates"
: > "$work/server.log"
start asked -SUEnableAutomaticChecks NO
sleep 10
if fetched appcast.xml; then stop "it looked by itself, so this proves nothing"; fi
quit asked
start asked -SUEnableAutomaticChecks NO -asksForUpdates YES
waits 60 says updateReady 9.0.0 || stop "it didn't offer the new version in Puddle's window, but said: $(defaults read "$id" updateAnswer 2>&1)"
[[ "$(windows asked)" == 0 ]] || stop "it opened a window of its own, which can end up behind others"
quit asked
waits 30 is_new asked || stop "what it was asked for was not put in after quitting"
echo "ok    it offered the new version in Puddle's window, and put it in after quitting"
# Until Sparkle's helper is gone, the new one takes the update for one that is still going in.
waits 60 is_settled || stop "Sparkle's helper is still running"
start asked -asksForUpdates YES
waits 60 says updateAnswer "You have the latest version, 9.0.0." || stop "the new one didn't say that it is the latest"
[[ "$(windows asked)" == 0 ]] || stop "it opened a window of its own to say that it is the latest"
echo "ok    the new one says that it is the latest"
quit asked
close
clear_settings
start asked -SUEnableAutomaticChecks NO -asksForUpdates YES
waits 60 says updateAnswer "The update didn't work." || stop "it kept quiet when it couldn't look"
echo "ok    it says when it can't look: $(defaults read "$id" updateAnswer)"
quit asked

# They have the same settings, which say that it looked just now, and then it wouldn't again for a week.
clear_settings
echo "One is offered an update made by a stranger"
offer fake bad; start guard
waits 60 fetched appcast.xml || stop "it never looked, so this proves nothing"
sleep 20; quit guard; sleep 10
[[ "$(version guard)" == 0.0.1 ]] || stop "it installed a stranger's update"
echo "ok    it refused the stranger's update"
close
rm -rf "$work" dist/rehearsal-build
echo "all passed"
