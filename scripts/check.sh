#!/bin/bash
# Rules that hold for all of the code, then the tests. Works on a Mac and on Linux.
source "$(dirname "$0")/env.sh"
failed=0
# never <why> <pattern> <files allowed to have it> <where to look...>
never() {
  local why="$1" pattern="$2" allowed="$3" hits; shift 3
  hits=$(grep -rnE --include='*.swift' "$pattern" "$@" | grep -vE "/($allowed)\.swift:" || true)
  if [[ -n "$hits" ]]; then failed=1; printf 'FAIL  %s\n%s\n' "$why" "$hits"; fi
}
never "PuddleCore holds the rules and must run anywhere." 'import (AppKit|SwiftUI|Combine|Vision|AVFoundation|CoreGraphics|Security)' - Sources/PuddleCore
never "Nothing is deleted. Captures go to the Trash." 'removeItem|unlink\(|rmdir\(|\.removeFile' DevTools Sources
never "Only Files.swift reaches the Trash." 'trashItem|recycle\(' Files Sources
never "Puddle doesn't use the internet." 'URLSession|URLRequest|NWConnection|import (Network|WebKit|CloudKit)' - Sources
never "Puddle never changes where macOS saves captures." 'screencapture.*\.set\(|CFPreferencesSet' - Sources
if [[ $failed == 1 ]]; then exit 1; fi
echo "rules hold"
for file in Sources/Puddle/*.swift; do swiftc -frontend -parse "$file"; done
exec scripts/test.sh
