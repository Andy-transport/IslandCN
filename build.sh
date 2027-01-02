#!/bin/bash
# Carrier build: Duo Pro 3.0 (3) (modified jinsb) on the xcode-27 runner.
set -e
cd "$(dirname "$0")"
ls -d /Applications/Xcode*.app 2>/dev/null || true
for v in 27.3 27.2 27.1 27.0; do
  CAND=$(ls -d /Applications/Xcode_${v}*.app 2>/dev/null | head -n 1)
  if [ -n "$CAND" ]; then sudo xcode-select -s "$CAND" || true; break; fi
done
xcodebuild -version
rm -rf work build
git clone https://github.com/34306/jinsb work
cd work
git checkout 388ee8c
git apply ../jinsb-progress.patch
tools/make_source.py source --inline jinsb/default_source.json
tools/make_stay.py
set +e
xcodebuild -project jinsb.xcodeproj -scheme jinsb -configuration Debug -sdk iphoneos -derivedDataPath build \
  DEVELOPMENT_TEAM= PRODUCT_BUNDLE_IDENTIFIER=com.34306.jinsb ARCHS=arm64e ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= \
  build 2>&1 | tee /tmp/xb.log | tail -5
RC=${PIPESTATUS[0]}
set -e
if [ "$RC" != "0" ]; then
  grep -E 'error:' /tmp/xb.log | head -30 | while IFS= read -r line; do echo "::error::$line"; done
  exit $RC
fi
APP=$(find build/Build/Products -maxdepth 2 -name "jinsb.app" | head -n 1)
echo "APP=$APP"
test -n "$APP"
file "$APP/jinsb"
plutil -extract CFBundleShortVersionString raw "$APP/Info.plist"
plutil -extract CFBundleVersion raw "$APP/Info.plist"
plutil -extract CFBundleDisplayName raw "$APP/Info.plist" || true
mkdir -p ../build/Payload
cp -R "$APP" ../build/Payload/
cd ../build
zip -r -y IslandCN.ipa Payload >/dev/null
ls -l IslandCN.ipa
unzip -l IslandCN.ipa | head -20
echo "OK Duo Pro 3.0 IPA built"
