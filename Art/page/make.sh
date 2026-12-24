#!/bin/zsh
# Redraws the town pictures on the website from the app as it is now. Needs cwebp (brew install webp).
set -e
cd "${0:A:h}/../.."
out=$(mktemp -d); mkdir -p build
swiftc -Onone -swift-version 5 -target $(uname -m)-apple-macos14.0 \
  $(ls Sources/*.swift | grep -v main.swift) Art/page/main.swift -o build/page
./build/page "$out"
# Just the island and its sky, without the words on top.
for f in "$out"/town-*.png; do cwebp -quiet -q 84 -crop 74 570 1610 1204 "$f" -o docs/img/${f:t:r}.webp; done
rm -r "$out"; echo "Done. Look at docs/img."
