#!/bin/zsh
# Checks the timer logic. "ui" presses everything; "gallery <folder>" and "setup <folder>" save pictures.
set -e
cd "${0:A:h}"
mkdir -p build
swiftc -O -swift-version 5 -target $(uname -m)-apple-macos14.0 \
  $(ls Sources/*.swift | grep -v main.swift) Tests/main.swift -o build/tests
if [[ $1 == ui ]]; then ./build/tests ui --start 10m; elif [[ $1 == setup ]]; then ./build/tests setup "$2" --start 10m; else ./build/tests "$@"; fi
