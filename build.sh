#!/bin/bash
# TEMP carrier build: Glasser 1.0.0 + zh-Hans localization.
# IslandCN build.sh is restored after this build (same pattern as the
# GlassForSlabs temp builds). Upstream: Mr-P0tat00/Glasser @ cf4dd16.
set -euo pipefail
cd "$(dirname "$0")"

echo "== select Xcode (prefer 27.3, then 27.2/27.1/27.0) =="
ls -d /Applications/Xcode*.app 2>/dev/null || echo "(none found)"
XCODE_SEL=""
for v in 27.3 27.2 27.1 27.0; do
  CAND=$(ls -d /Applications/Xcode_${v}*.app 2>/dev/null | head -n 1 || true)
  if [ -n "$CAND" ]; then XCODE_SEL="$CAND"; break; fi
done
if [ -n "$XCODE_SEL" ]; then
  echo "Selecting Xcode: $XCODE_SEL"
  sudo xcode-select -s "$XCODE_SEL" || echo "xcode-select failed; continuing with default"
fi
echo "Xcode version:"; xcodebuild -version
echo "iOS SDK version:"; xcrun -sdk iphoneos --show-sdk-version
echo "ldid: $(command -v ldid || echo absent)"

echo "== clone Glasser upstream @ cf4dd16 =="
rm -rf Glasser-src build
git clone https://github.com/Mr-P0tat00/Glasser.git Glasser-src
cd Glasser-src
git checkout cf4dd165008e1913b3bd6bf0f8aa9a98ece27ce0
git apply ../glasser-zh.patch
git diff --stat
cd ..

echo "== build unsigned IPA via upstream script =="
chmod +x Glasser-src/scripts/build_ipa.sh
(cd Glasser-src && ./scripts/build_ipa.sh)

echo "== verify package =="
test -f Glasser-src/build/Glasser.ipa
unzip -l Glasser-src/build/Glasser.ipa | head -40
rm -rf verify && mkdir verify
(cd verify && unzip -q ../Glasser-src/build/Glasser.ipa)
APP="verify/Payload/Glasser.app"
test -d "$APP"
plutil -extract CFBundleIdentifier raw "$APP/Info.plist"
plutil -extract CFBundleShortVersionString raw "$APP/Info.plist"
plutil -extract CFBundleVersion raw "$APP/Info.plist"
plutil -extract MinimumOSVersion raw "$APP/Info.plist" || true
file "$APP/Glasser"
ls "$APP" | grep -i lproj || true
find "$APP" -path '*zh-Hans*' | head
if [ -f "$APP/zh-Hans.lproj/Localizable.strings" ]; then
  plutil -convert xml1 -o - "$APP/zh-Hans.lproj/Localizable.strings" > /tmp/zh.xml 2>/dev/null || cp "$APP/zh-Hans.lproj/Localizable.strings" /tmp/zh.xml
  grep -c "应用玻璃控制" /tmp/zh.xml || true
  grep -c "控制中心背景" /tmp/zh.xml || true
fi
codesign -dv "$APP" 2>&1 | head -5 || echo "no code signature (unsigned, expected)"

echo "== stage artifact for IslandCN workflow =="
mkdir -p build
cp Glasser-src/build/Glasser.ipa build/IslandCN.ipa
ls -lh build/IslandCN.ipa
shasum -a 256 build/IslandCN.ipa
