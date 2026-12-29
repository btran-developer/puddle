#!/bin/bash
# Tries scripts/ship.sh on a made-up app, with stand-ins for macOS's tools and for GitHub. Sends nothing, and touches nothing outside a temporary folder.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" GIT_CONFIG_NOSYSTEM=1 SHIP_WAIT=0 HUB="$T/hub"
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR
mkdir -p "$HOME" "$T/bin" "$HUB"
git config --global user.name T; git config --global user.email private@example.com
bin() { cat > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
bin plutil <<'S'
#!/bin/bash
# plutil -extract KEY raw FILE
perl -0ne 'BEGIN { $k = shift } if (m{<key>\Q$k\E</key>\s*<string>([^<]*)<}) { print "$1\n"; $f = 1 } END { exit !$f }' "$2" "$4"
S
bin codesign <<'S'
#!/bin/bash
if [[ "$1" == -dvv ]]; then echo "Authority=${FAKE_CERT:-Made Up Signing}" >&2; fi
S
bin lipo <<<'#!/bin/bash'
bin ditto <<'S'
#!/bin/bash
cp -R "$1" "$2"
S
bin hdiutil <<'S'
#!/bin/bash
if [[ "$1" == create ]]; then tar cf "${@: -1}" -C "$6" .; fi
S
bin curl <<'S'
#!/bin/bash
cat "$HUB/public/appcast.xml"
S
bin gh <<'S'
#!/bin/bash
case "$1 $2" in
  "auth status") exit "${FAKE_SIGNED_OUT:-0}" ;;
  "api "*) echo "${FAKE_PRIVATE:-false}" ;;
  "release view") [[ -d "$HUB/draft" ]] && echo true || { [[ -d "$HUB/public" ]] && grep -qx "$3" "$HUB/public/tag" && echo false; } ;;
  "release delete") rm -r "$HUB/draft" ;;
  "release create") mkdir "$HUB/draft"; echo "$3" > "$HUB/draft/tag"; for a in "$@"; do [[ "$a" == */files/* ]] && cp "$a" "$HUB/draft/"; done; true ;;
  "release download") mkdir -p "$7"; cp "$HUB/draft/"* "$7/"; if [[ -n "${FAKE_BAD:-}" ]]; then echo x >> "$7/Made.dmg"; fi ;;
  "release edit") rm -rf "$HUB/public"; mv "$HUB/draft" "$HUB/public" ;;
  "repo clone") git clone -q "$HUB/tap.git" "$4" ;;
  *) echo "gh $*" >&2; exit 1 ;;
esac
S
export PATH="$T/bin:$PATH"

A="$T/app"; mkdir -p "$A/scripts" "$A/.build/artifacts/sparkle/Sparkle/bin"
cp "$here/ship.sh" "$here/first-open.txt" "$A/scripts/"
cat > "$A/.build/artifacts/sparkle/Sparkle/bin/generate_appcast" <<'S'
#!/bin/bash
v="$(sed -E 's/.*<string>([0-9.]+)<.*/\1/' "$SHIP_TEST_APP/scripts/Info.plist" | grep -E '^[0-9.]+$' | head -1)"
echo "<sparkle:version>$v</sparkle:version> sparkle:edSignature" > "${@: -1}/appcast.xml"
S
chmod +x "$A/.build/artifacts/sparkle/Sparkle/bin/generate_appcast"; export SHIP_TEST_APP="$A"
printf '<key>CFBundleShortVersionString</key><string>0.1.0</string>\n' > "$A/scripts/Info.plist"
printf '.build*/\n' > "$A/.gitignore"
cat > "$A/scripts/ship.conf" <<'S'
APP=Made BUNDLE_ID=made.up ABOUT="Made up" PLISTS=(scripts/Info.plist) DOWNLOADS=me/made TAP=me/tap CASK=made CASK_MACOS=":tahoe" CHIPS=arm64 PUBLIC_KEY=key KEY_NAME=made CERTIFICATE="Made Up Signing"
check() { [[ -z "${FAKE_FAULT:-}" ]]; }
build() {
  mkdir -p "$1/Made.app/Contents/MacOS"; : > "$1/Made.app/Contents/MacOS/Made"
  [[ -z "${FAKE_LEAK:-}" ]] || echo "$HOME/x" > "$1/Made.app/leak"
  for pair in "CFBundleIdentifier $BUNDLE_ID" "CFBundleShortVersionString $2" "CFBundleVersion $2" "SUFeedURL $FEED" "SUPublicEDKey $PUBLIC_KEY"; do
    echo "<key>${pair%% *}</key><string>${pair#* }</string>"; done > "$1/Made.app/Contents/Info.plist"
}
S
git init -q --bare -b main "$T/remote.git"; git init -q --bare -b main "$HUB/tap.git"
cd "$A"; git init -q -b main; git config user.email public@example.com; git remote add origin "$T/remote.git"; git add -A; git commit -qm "chore: begin"; git tag v0.1.0; git push -q origin main v0.1.0

made=0 wrong=0
ok() { made=$((made + 1)); if eval "$2"; then echo "ok    $1"; else echo "FAIL  $1"; wrong=$((wrong + 1)); sed 's/^/      /' "$T/said"; fi; }
ship() { status=0; scripts/ship.sh "$@" > "$T/said" 2>&1 < /dev/null || status=$?; }
says() { grep -qF -- "$1" "$T/said"; }
# By a pipe, because Linux takes no argument as long as one of these.
commit() { echo "$1" >> notes; git add -A; printf "%s\n" "$1" | git commit -qF -; }
version() { sed -E 's/.*<string>(.*)<.*/\1/' scripts/Info.plist; }
there() { git -C "$T/remote.git" rev-parse -q --verify "$1" 2> /dev/null; }

ship; ok "nothing new is no version" '[[ $status -ne 0 ]] && says "nothing new"'
commit "fix(list): keep the row"; first="$(there main)"
FAKE_PRIVATE=true ship; ok "a private place for downloads is refused before anything changes" '[[ $status -ne 0 && "$(version)" == 0.1.0 ]] && says "public"'
FAKE_SIGNED_OUT=1 ship; ok "and so is a gh that isn't signed in" '[[ $status -ne 0 && "$(version)" == 0.1.0 ]]'
echo x > stray; ship; rm stray; ok "and so is something that isn't committed" '[[ $status -ne 0 ]] && says "committed"'
FAKE_FAULT=1 ship; ok "a failing check stops it, with no draft" '[[ $status -ne 0 && ! -d "$HUB/draft" ]]'
ok "a fix raises the last number" '[[ "$(version)" == 0.1.1 ]]'
FAKE_CERT=Other ship; ok "another certificate stops it" '[[ $status -ne 0 && ! -d "$HUB/draft" ]] && says "permissions"'
FAKE_LEAK=1 ship; ok "the name of the home folder in the app stops it" '[[ $status -ne 0 && ! -d "$HUB/draft" ]]'
FAKE_BAD=1 ship; ok "a draft that came back changed can't be published" '[[ $status -ne 0 && ! -f .build-ship/ready ]]'
ship; ok "then it makes a draft, over the one that is there, and raises nothing twice" '[[ $status -eq 0 && -d "$HUB/draft" && "$(version)" == 0.1.1 ]]'
ok "and stops, because nobody said yes" '[[ ! -d "$HUB/public" && "$(there main)" == "$first" ]] && ! there v0.1.1 && says "Nothing is published"'
ok "what people read is in words, without the type" 'says "**Mended**" && says "- List: keep the row"'
ship --publish; ok "published: main, the tag, the download and Homebrew" '[[ $status -eq 0 && "$(there main)" == "$(git rev-parse HEAD)" && "$(there v0.1.1)" == "$(git rev-parse HEAD)" && -d "$HUB/public" ]] && git -C "$HUB/tap.git" show main:Casks/made.rb | grep "version \"0.1.1\"" > /dev/null'
ok "its commit has the address of this repository, not the Mac's usual one" '[[ "$(git -C "$HUB/tap.git" log -1 --format="%ae %ce" main)" == "public@example.com public@example.com" ]]'
ok "the entry has the sum of the download" 'git -C "$HUB/tap.git" show main:Casks/made.rb | grep "$(cut -d" " -f1 "$HUB/public/Made.dmg.sha256")" > /dev/null'
ok "the entry takes off macOS's mark in the way that Homebrew keeps" 'git -C "$HUB/tap.git" show main:Casks/made.rb > "$T/entry" && grep -qF "postflight_steps do" "$T/entry" && ! grep -q "postflight do" "$T/entry" && grep -qF "\"{{appdir}}/Made.app\"" "$T/entry"'
ship --publish; ok "not twice" '[[ $status -ne 0 ]]'
commit "fix: one"; commit "feat(view): show more"; commit "docs: a page"; commit "fix(release): sweep up"
# More than fits into a pipe, after the word that decides: whoever stops reading there makes git fail.
commit "docs: $(printf 'x%.0s' {1..200000})"
ship; ok "something new raises the middle number" '[[ $status -eq 0 && "$(version)" == 0.2.0 ]] && says "- View: show more" && says "- One" && ! says "a page"'
ok "and nobody reads what was done to the release itself" '! says "weep up"'
commit "fix: late"
ship --publish; ok "a commit after the draft stops it" '[[ $status -ne 0 ]] && says "after the draft" && ! there v0.2.0'
ship; echo x >> .build-ship/0.2.0/files/Made.dmg
ship --publish; ok "and so does a download that changed" '[[ $status -ne 0 ]] && ! there v0.2.0'
ship; mv "$T/remote.git/refs/heads/main" "$T/kept" 2> /dev/null || true
printf '#!/bin/bash\nexit 1\n' > "$T/remote.git/hooks/pre-receive"; chmod +x "$T/remote.git/hooks/pre-receive"
[[ ! -f "$T/kept" ]] || mv "$T/kept" "$T/remote.git/refs/heads/main"
ship --publish; ok "when GitHub refuses main, nothing is out" '[[ $status -ne 0 ]] && ! there v0.2.0 && [[ -d "$HUB/draft" ]] && ! git rev-parse -q --verify v0.2.0 > /dev/null'
rm "$T/remote.git/hooks/pre-receive"; mv "$HUB/tap.git" "$HUB/gone"
ship --publish; ok "without Homebrew's place it is out all the same, and says so" '[[ $status -eq 0 && "$(there v0.2.0)" == "$(git rev-parse HEAD)" ]] && says "Homebrew"'

echo "$made checks, $wrong failed"
[[ $wrong -eq 0 ]]
