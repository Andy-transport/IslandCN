#!/bin/bash
set -e
cd "$(dirname "$0")"
ls -d /Applications/Xcode*.app 2>/dev/null || true
for v in 27.3 27.2 27.1 27.0; do C=$(ls -d /Applications/Xcode_${v}*.app 2>/dev/null | head -1); if [ -n "$C" ]; then sudo xcode-select -s "$C" || true; break; fi; done
xcodebuild -version
rm -rf work build; mkdir -p build
git clone https://github.com/34306/jinsb.git work
cd work && git checkout 388ee8c && git apply --binary ../jinsb-progress.patch
python3 tools/make_source.py source --inline jinsb/default_source.json >/dev/null || true
python3 tools/make_stay.py || true
xcodebuild -project jinsb.xcodeproj -scheme jinsb -configuration Debug -sdk iphoneos -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO PRODUCT_BUNDLE_IDENTIFIER=com.34306.jinsb ARCHS=arm64e ONLY_ACTIVE_ARCH=NO build
APP=$(find build -name '*.app' -maxdepth 4 | head -1); echo "APP=$APP"
mkdir -p ../build/Payload && cp -R "$APP" ../build/Payload/
cd ../build && zip -qry IslandCN.ipa Payload && ls -l IslandCN.ipa
