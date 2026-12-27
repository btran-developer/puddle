#!/bin/bash
# Makes assets/Puddle.icns from the pictures in assets/Puddle.iconset. Needs a Mac.
# The pictures are drawn from Puddle.svg, and from PuddleSmall.svg for 16 and 32 pixels.
source "$(dirname "$0")/env.sh"
# Not put together by hand: macOS shows wrong colors when the two smallest sizes are kept as PNG.
iconutil --convert icns --output assets/Puddle.icns assets/Puddle.iconset
echo "made assets/Puddle.icns"
