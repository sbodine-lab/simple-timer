#!/bin/zsh
# Builds "Pip the Timer.app" next to this script. Needs only Apple's Command Line Tools.
set -e
cd "${0:A:h}"
app="build/Pip the Timer.app"
# The version is the first line of CHANGELOG.md, and the build number goes up with each one (four early ones are not in there).
version=$(sed -n '1s/^# //p' CHANGELOG.md) build=$(($(grep -c '^# ' CHANGELOG.md) + 4))
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
# Your own kind of Mac by default. "./build.sh all" makes one app for Apple silicon and Intel.
chips=($(uname -m)); [[ $1 == all ]] && chips=(arm64 x86_64)
jobs=()
for chip in $chips; do
  swiftc -O -whole-module-optimization -swift-version 5 -target $chip-apple-macos14.0 \
    Sources/*.swift -o "build/PipTheTimer-$chip" & jobs+=($!)
done
for job in $jobs; do wait $job; done
lipo -create build/PipTheTimer-${^chips} -output "$app/Contents/MacOS/PipTheTimer"
rm build/PipTheTimer-${^chips}
cp AppIcon.icns "$app/Contents/Resources/"
cp CHANGELOG.md "$app/Contents/Resources/"
mkdir -p "$app/Contents/Resources/town"
# The town's pictures at a fifth of the size, with nothing you could see lost.
sips -s format heic -s formatOptions 80 Art/town/*.png --out "$app/Contents/Resources/town" >/dev/null 2>&1
cp -R Art/icons "$app/Contents/Resources/icons"
cat > "$app/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Pip the Timer</string>
<key>CFBundleDisplayName</key><string>Pip the Timer</string>
<key>CFBundleExecutable</key><string>PipTheTimer</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleIdentifier</key><string>local.simpletimer</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$build</string>
<key>NSHumanReadableCopyright</key><string>MIT License</string>
<key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSCalendarsFullAccessUsageDescription</key><string>Pip looks for deadlines in your calendar when you ask, so Pip can count the days. Your calendar stays on your Mac.</string>
<key>NSAppleEventsUsageDescription</key><string>Pip the Timer reads the web addresses of your tabs, to bring you back to your work and to show your reminder on sites you block. The addresses stay on your Mac.</string>
</dict></plist>
P
codesign --force --sign - "$app"
echo "Built $PWD/$app"
