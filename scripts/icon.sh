#!/bin/bash
# Makes assets/Puddle.icns from the pictures in assets/Puddle.iconset. Needs a Mac.
# The pictures are drawn from Puddle.svg, and from PuddleSmall.svg for 16 and 32 pixels.
# icon_16x16@2x.png alone has a margin (13/16 of the width), or macOS 26 puts it on a grey plate.
source "$(dirname "$0")/env.sh"
# Not put together by hand: macOS shows wrong colors when the two smallest sizes are kept as PNG.
iconutil --convert icns --output assets/Puddle.icns assets/Puddle.iconset
echo "made assets/Puddle.icns"
