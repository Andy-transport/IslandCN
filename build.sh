#!/bin/bash
# Temporary carrier build: jinsb 2.6.2 (modified). Restored after build.
set -e
cd "$(dirname "$0")"

echo "== select Xcode =="
ls -d /Applications/Xcode*.app 2>/dev/null || echo "(none found)"
XCODE_SEL=""
for v in 27.3 27.2 27.1 27.0; do
  CAND=$(ls -d /Applications/Xcode_${v}*.app 2>/dev/null | head -n 1)
  if [ -n "$CAND" ]; then XCODE_SEL="$CAND"; break; fi
done
if [ -n "$XCODE_SEL" ]; then
  echo "Selecting Xcode: $XCODE_SEL"
  sudo xcode-select -s "$XCODE_SEL" || echo "xcode-select failed; continuing"
fi
xcodebuild -version
xcrun -sdk iphoneos --show-sdk-version

echo "== clone jinsb 2.6.0 base and apply patch =="
rm -rf src build
git clone https://github.com/34306/jinsb.git src
cd src
git checkout 388ee8c
git apply ../jinsb-progress.patch
grep -m1 "MARKETING_VERSION" jinsb.xcodeproj/project.pbxproj

echo "== generate sources =="
python3 tools/make_source.py source --inline jinsb/default_source.json
python3 tools/make_stay.py || true
ls tools/

echo "== xcodebuild (unsigned, arm64e) =="
xcodebuild -project jinsb.xcodeproj -scheme jinsb -configuration Debug -sdk iphoneos \
  -derivedDataPath build \
  DEVELOPMENT_TEAM= PRODUCT_BUNDLE_IDENTIFIER=com.34306.jinsb \
  ARCHS=arm64e ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= \
  build

APP=$(find build/Build/Products -maxdepth 2 -name "jinsb.app" | head -n 1)
echo "APP=$APP"
test -n "$APP"
file "$APP/jinsb"
plutil -extract CFBundleIdentifier raw "$APP/Info.plist"
plutil -extract CFBundleShortVersionString raw "$APP/Info.plist"
plutil -extract CFBundleVersion raw "$APP/Info.plist"

echo "== package IPA =="
cd ..
mkdir -p build/Payload
cp -R "src/$APP" build/Payload/
cd build
zip -r -y IslandCN.ipa Payload >/dev/null
ls -l IslandCN.ipa
unzip -l IslandCN.ipa | head -20
echo "OK jinsb IPA packaged as build/IslandCN.ipa"
