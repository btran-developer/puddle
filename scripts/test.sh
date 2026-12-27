#!/bin/bash
# Runs the unit tests, on a Mac or on Linux. Extra arguments go to `swift test`.
source "$(dirname "$0")/env.sh"
# The Command Line Tools ship Swift Testing, but outside the default search paths.
if [[ "$TOOLS" == *CommandLineTools* ]]; then
  FW="$TOOLS/Library/Developer/Frameworks"
  SWIFT_FLAGS+=(
    -Xswiftc "-F$FW" -Xswiftc -plugin-path -Xswiftc "$TOOLS/usr/lib/swift/host/plugins/testing"
    -Xlinker "-F$FW" -Xlinker -rpath -Xlinker "$FW" -Xlinker -rpath -Xlinker "$TOOLS/Library/Developer/usr/lib"
  )
fi
exec swift test --scratch-path .build-tests ${SWIFT_FLAGS[@]+"${SWIFT_FLAGS[@]}"} "$@"
