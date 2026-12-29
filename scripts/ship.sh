#!/bin/bash
# One command from finished work to a new version that people get. docs/release.md has the whole story.
#
#   scripts/ship.sh             does everything up to a draft on GitHub that nobody else sees, then asks whether to publish
#   scripts/ship.sh --publish   publishes that draft. For when the first run had nobody to ask
#   scripts/ship.sh --trial     builds the download and its feed with a throwaway key, sends nothing, and changes nothing
#   scripts/ship.sh --make-key  once, before the first version
#
# What differs from app to app is in scripts/ship.conf.
set -euo pipefail
cd "$(dirname "$0")/.."
stop() { echo "not shipped: $1" >&2; exit 1; }
say() { echo "— $1"; }
source scripts/ship.conf

mode="${1:-}"
case "$mode" in ""|--publish|--trial|--make-key) ;; *) sed -n '4,7s/^#  *//p' "$0" >&2; exit 2 ;; esac
[[ $# -le 1 ]] || stop "one option at a time"

tools=.build/artifacts/sparkle/Sparkle/bin
FEED="https://github.com/$DOWNLOADS/releases/latest/download/appcast.xml"
OUT=.build-ship
number() { plutil -extract CFBundleShortVersionString raw "${PLISTS[0]}"; }
released() { git rev-parse -q --verify "refs/tags/v$1" >/dev/null; }

if [[ "$mode" == --make-key ]]; then
  [[ -z "$PUBLIC_KEY" ]] || stop "there is a key already. Another one would cut off everyone who has $APP"
  swift package resolve
  "$tools/generate_keys" --account "$KEY_NAME"
  echo "Put the public key in scripts/ship.conf. Then keep a copy of the private one in a password manager: without it nobody can be updated."
  echo "  $tools/generate_keys --account $KEY_NAME -x FILE   writes it to a file. Delete that file afterwards."
  exit
fi

# --- What changed, by the types of the commits. The person's own words count: what only developers notice is left out.
since() { git describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null || true; }
subjects() { local last; last="$(since)"; git log --no-merges --reverse --format=%s ${last:+"$last..HEAD"}; }
# "fix(settings): fit short screens" reads "Settings: fit short screens". What was done to these scripts and checks concerns nobody else.
of_type() {
  subjects | sed -nE -e '/^[a-z]+\((release|build|ci|test)\)/d' -e "s/^($1)\(([^)]+)\)!?: +(.*)/\2: \3/p" -e "s/^($1)!?: +(.*)/\2/p" \
    | awk 'NF && !seen[$0]++ { print "- " toupper(substr($0, 1, 1)) substr($0, 2) }'
}
notes() {
  local none=yes title kind found
  while IFS='|' read -r kind title; do
    found="$(of_type "$kind")"
    [[ -n "$found" ]] || continue
    [[ $none == yes ]] || echo
    none=no
    printf '**%s**\n\n%s\n' "$title" "$found"
  done <<'KINDS'
feat|New
fix|Mended
perf|Faster
KINDS
  if [[ $none == yes ]]; then echo "Small improvements."; fi
}
# Something new raises the middle number, anything else the last one.
next() {
  local major minor patch
  IFS=. read -r major minor patch <<< "$1"
  # Not grep -q: it stops reading at the first one, git then fails, and with pipefail that means "nothing new".
  if subjects | grep -E '^(feat(\([^)]*\))?!?|[a-z]+(\([^)]*\))?!): ' > /dev/null; then echo "$major.$((minor + 1)).0"; else echo "$major.$minor.$((${patch:-0} + 1))"; fi
}
raise() {
  local plist
  for plist in "${PLISTS[@]}"; do
    OLD="$1" NEW="$2" perl -0pi -e 's{(<key>CFBundle(?:ShortVersionString|Version)</key>\s*<string>)\Q$ENV{OLD}\E(</string>)}{$1$ENV{NEW}$2}g' "$plist"
  done
  [[ "$(number)" == "$2" ]] || stop "the version could not be raised in ${PLISTS[0]}"
}

# --- The app, before anybody gets it
inspect() {
  local app="$1" version="$2" wanted="$3" plist="$1/Contents/Info.plist" key value signed chip
  while IFS='|' read -r key value; do
    [[ "$(plutil -extract "$key" raw "$plist")" == "$value" ]] || stop "$key of the app isn't $value"
  done <<PAIRS
CFBundleIdentifier|$BUNDLE_ID
CFBundleShortVersionString|$version
CFBundleVersion|$version
SUFeedURL|$FEED
SUPublicEDKey|$PUBLIC_KEY
PAIRS
  codesign --verify --deep --strict "$app" || stop "the app's signature is broken"
  signed="$(codesign -dvv "$app" 2>&1)"
  if [[ "$wanted" == yes ]]; then grep -Fxq "Authority=$CERTIFICATE" <<< "$signed" || stop "the app isn't signed with \"$CERTIFICATE\", so everyone would lose the permissions they gave"; fi
  for chip in $CHIPS; do lipo "$app/Contents/MacOS/$APP" -verify_arch "$chip" || stop "the app doesn't run on $chip"; done
  if grep -rqF "$HOME/" "$app"; then grep -rlF "$HOME/" "$app" >&2; stop "the app names your home folder, and with it you"; fi
}

# The window's title says what to do in it.
pack() {
  local app="$1" image="$2" stage
  stage="$(mktemp -d)"
  ditto "$app" "$stage/$APP.app"
  ln -s /Applications "$stage/Applications"
  sed "s/@APP@/$APP/g" scripts/first-open.txt > "$stage/If macOS stops $APP.txt"
  hdiutil create -quiet -volname "Drag $APP to Applications" -srcfolder "$stage" -fs HFS+ -format UDZO "$image"
  hdiutil verify -quiet "$image"
  rm -rf "$stage"
}

cask() {
  local version="$1" sum="$2" arch=""
  if [[ "$CHIPS" == arm64 ]]; then arch=$'\n  depends_on arch: :arm64'; fi
  cat <<CASK
# Written by scripts/ship.sh of $APP. Don't change it by hand.
cask "$CASK" do
  version "$version"
  sha256 "$sum"

  url "https://github.com/$DOWNLOADS/releases/download/v#{version}/$APP.dmg"
  name "$APP"
  desc "$ABOUT"
  homepage "https://github.com/$DOWNLOADS"

  auto_updates true
  depends_on macos: $CASK_MACOS$arch

  app "$APP.app"

  # $APP has a certificate of its own, and Apple hasn't checked it. macOS refuses to open such a download as long as it carries this mark.
  # Homebrew keeps this kind of block for taps like this one until 11 December 2027.
  postflight do
    system_command "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "#{appdir}/$APP.app"]
  end

  uninstall quit: "$BUNDLE_ID"

  caveats <<~EOS
    Apple checks apps only for makers who pay a yearly fee, and $APP doesn't.
    This install took away the mark that makes macOS stop such apps.
    $APP updates itself, so "brew upgrade" leaves it alone.
  EOS
end
CASK
}

# make FOLDER VERSION: the download, its feed and the entry for Homebrew, from FOLDER/app
make_files() {
  local out="$1" version="$2" sum; shift 2
  mkdir -p "$out/files"
  pack "$out/app/$APP.app" "$out/files/$APP.dmg"
  "$tools/generate_appcast" "$@" --download-url-prefix "https://github.com/$DOWNLOADS/releases/download/v$version/" "$out/files" > /dev/null
  grep -q "sparkle:edSignature" "$out/files/appcast.xml" || stop "the feed isn't signed, so every copy would refuse it"
  grep -Fq "<sparkle:version>$version</sparkle:version>" "$out/files/appcast.xml" || stop "the feed doesn't offer $version"
  sum="$(shasum -a 256 "$out/files/$APP.dmg" | cut -d' ' -f1)"
  echo "$sum  $APP.dmg" > "$out/files/$APP.dmg.sha256"
  notes > "$out/notes.md"
  if [[ -n "$TAP" ]]; then cask "$version" "$sum" > "$out/$CASK.rb"; fi
}

if [[ "$mode" == --trial ]]; then
  version="$(number)" out="$OUT/trial"
  rm -rf "$out"; mkdir -p "$out"
  swift package resolve
  key="$(mktemp -d)"
  trap 'rm -rf "$key"' EXIT
  # Never in the Keychain, and gone afterwards.
  echo 'import CryptoKit
let k = Curve25519.Signing.PrivateKey()
print(k.rawRepresentation.base64EncodedString(), k.publicKey.rawRepresentation.base64EncodedString())' > "$key/make.swift"
  read -r private PUBLIC_KEY < <(swift "$key/make.swift")
  printf %s "$private" > "$key/private"
  build_trial "$out/app"
  inspect "$out/app/$APP.app" "$version" no
  make_files "$out" "$version" --ed-key-file "$key/private"
  echo "The trial of $version is in $PWD/$out. Don't share it: nothing can update it."
  exit
fi

# --- From here on it is the real one
[[ -n "$PUBLIC_KEY" ]] || stop "there is no key for updates yet: scripts/ship.sh --make-key"
command -v gh > /dev/null || stop "GitHub's command gh isn't installed"
gh auth status > /dev/null 2>&1 || stop "gh isn't signed in to GitHub: gh auth login"
[[ "$(gh api "repos/$DOWNLOADS" --jq .private)" == false ]] || stop "$DOWNLOADS isn't public, so nobody could download or update"
[[ -z "$(git status --porcelain)" ]] || stop "something isn't committed"
git fetch -q --tags origin main
git merge-base --is-ancestor origin/main HEAD || stop "GitHub's main has more than is here: git pull"

publish() {
  local version head
  [[ -f "$OUT/ready" ]] || stop "there is no draft. Run scripts/ship.sh first"
  read -r version head < "$OUT/ready"
  local out="$OUT/$version" there clone
  [[ "$(git rev-parse HEAD)" == "$head" ]] || stop "something was committed after the draft of $version. Run scripts/ship.sh again"
  (cd "$out/files" && shasum -a 256 -c --quiet "$APP.dmg.sha256") || stop "the download changed since it was made"
  git rev-parse -q --verify "refs/tags/v$version" > /dev/null || git tag "v$version"
  [[ "$(git rev-parse "v$version^{commit}")" == "$head" ]] || stop "the tag v$version is on another commit"
  # Both or neither. When this is refused, nobody has seen anything yet.
  git push -q --atomic origin "$head:refs/heads/main" "refs/tags/v$version" || { git tag -d "v$version" > /dev/null; stop "GitHub refused the new version in main"; }
  gh release edit "v$version" --repo "$DOWNLOADS" --draft=false --latest > /dev/null
  rm "$OUT/ready"
  say "$APP $version is out: https://github.com/$DOWNLOADS/releases/tag/v$version"
  # What a copy that is a version behind will read. GitHub can need a moment.
  there=no
  for _ in 1 2 3 4 5 6; do
    if curl -fsSL "$FEED" 2>/dev/null | cmp -s - "$out/files/appcast.xml"; then there=yes; break; fi
    sleep "${SHIP_WAIT:-5}"
  done
  if [[ $there == yes ]]; then say "Copies that people have will find it by themselves"
  else echo "LOOK: the feed at $FEED isn't the new one yet. Updates arrive only once it is." >&2; fi
  if [[ -n "$TAP" ]]; then
    clone="$(mktemp -d)"
    # By the name and address that belong to this repository: the Mac's usual ones could be private, and the tap is public.
    if gh repo clone "$TAP" "$clone/tap" -- -q 2>/dev/null && mkdir -p "$clone/tap/Casks" && cp "$out/$CASK.rb" "$clone/tap/Casks/" \
      && git -C "$clone/tap" add Casks && git -C "$clone/tap" -c user.name="$(git config user.name)" -c user.email="$(git config user.email)" commit -qm "$CASK $version" && git -C "$clone/tap" push -q origin HEAD; then say "Homebrew has it, too"
    else echo "LOOK: Homebrew's entry was not changed. It is in $out/$CASK.rb and belongs into $TAP. The download and the updates don't need it." >&2; fi
    rm -rf "$clone"
  fi
}
if [[ "$mode" == --publish ]]; then publish; exit; fi

version="$(number)"
if released "$version"; then
  if [[ "$(git rev-parse "v$version^{commit}")" == "$(git rev-parse HEAD)" ]]; then stop "$version is this very commit. There is nothing new"; fi
  old="$version" version="$(next "$version")"
  if released "$version"; then stop "$version is out already"; fi
  raise "$old" "$version"
  git commit -qam "chore(release): $version"
  say "The version is now $version. This is only on this Mac until it is published"
fi

say "Checking $version"
check
out="$OUT/$version"
rm -rf "$out" "$OUT/ready"; mkdir -p "$out"
say "Building $version"
build "$out/app" "$version"
inspect "$out/app/$APP.app" "$version" yes
make_files "$out" "$version" --account "$KEY_NAME"

say "Saving a draft that only you can see"
if gh release view "v$version" --repo "$DOWNLOADS" --json isDraft --jq .isDraft > "$out/draft" 2>/dev/null; then
  [[ "$(cat "$out/draft")" == true ]] || stop "$version is published already"
  gh release delete "v$version" --repo "$DOWNLOADS" --yes
fi
gh release create "v$version" --repo "$DOWNLOADS" --draft --title "$APP $version" --notes-file "$out/notes.md" "$out/files/$APP.dmg" "$out/files/appcast.xml" "$out/files/$APP.dmg.sha256" > /dev/null
gh release download "v$version" --repo "$DOWNLOADS" --dir "$out/back"
for file in "$APP.dmg" appcast.xml "$APP.dmg.sha256"; do cmp "$out/files/$file" "$out/back/$file" || stop "$file came back from GitHub changed"; done
echo "$version $(git rev-parse HEAD)" > "$OUT/ready"

echo; echo "$APP $version is ready. People will read:"; echo; cat "$out/notes.md"; echo
if [[ -t 0 ]]; then
  read -r -p "Publish it now? Everyone who has $APP gets it. [yes/no] " answer
  if [[ "$answer" == yes ]]; then publish; exit; fi
fi
echo "Nothing is published. When it should be: scripts/ship.sh --publish"
