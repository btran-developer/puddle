# Shared by the other scripts. Source it, don't run it.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
SWIFT_FLAGS=()
TOOLS=
if [[ "$(uname)" == Darwin ]]; then
  # SwiftPM's default build system doesn't start with only the Command Line Tools.
  SWIFT_FLAGS+=(--build-system native)
  TOOLS="$(xcode-select -p)"
  # So that something that only exists in a newer macOS is a compile error.
  if [[ -z "${SDKROOT:-}" && -d "$TOOLS/SDKs/MacOSX26.sdk" ]]; then export SDKROOT="$TOOLS/SDKs/MacOSX26.sdk"; fi
fi
