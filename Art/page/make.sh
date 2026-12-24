#!/bin/zsh
# Redraws the town pictures on the website from the app as it is now. Needs cwebp (brew install webp).
set -e
cd "${0:A:h}/../.."
out=$(mktemp -d); mkdir -p build
swiftc -Onone -swift-version 5 -target $(uname -m)-apple-macos14.0 \
  $(ls Sources/*.swift | grep -v main.swift) Art/page/main.swift -o build/page
./build/page "$out"
# Just the island and its sky, without the words on top.
for t in day night; do cwebp -quiet -q 84 -crop 50 560 1658 1240 "$out/town-$t.png" -o docs/img/town-$t.webp; done
rm -r "$out"; echo "Done. Look at docs/img."
