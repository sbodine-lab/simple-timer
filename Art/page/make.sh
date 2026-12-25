#!/bin/zsh
# Redraws the town and the timers on the website from the app as it is now. Needs cwebp (brew install webp).
set -e
cd "${0:A:h}/../.."
out=$(mktemp -d); mkdir -p build
swiftc -Onone -swift-version 5 -target $(uname -m)-apple-macos14.0 \
  $(ls Sources/*.swift | grep -v main.swift) Art/page/main.swift -o build/page
./build/page "$out"
for f in "$out"/timer-*.png; do cwebp -quiet -q 88 -alpha_q 90 "$f" -o docs/img/${f:t:r}.webp; done
# Just the island and its sky, without the words on top.
for f in "$out"/town-*.png; do cwebp -quiet -q 84 -crop 74 570 1610 1204 "$f" -o docs/img/${f:t:r}.webp; done
# Pip, cut to the edge of the dot.
for m in hello happy work wow doubt push rest cheer; do cwebp -quiet -q 90 -alpha_q 95 -crop 98 164 444 444 Art/icons/pip-$m.png -o docs/img/pip-$m.webp; done
# The pieces to build with, just as they are in the town.
mkdir -p docs/img/build
cwebp -quiet -q 86 -alpha_q 90 Art/icons/plot.png -o docs/img/build/plot.webp
for n in cottage home villa cottage-b home-b villa-b cottage-h home-h villa-h schoolhouse school campus branch bank hq; do
  cwebp -quiet -q 86 -alpha_q 90 Art/town/$n.png -o docs/img/build/$n.webp
done
rm -r "$out"; echo "Done. Look at docs/img."
