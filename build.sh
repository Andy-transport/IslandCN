#!/bin/bash
# Temporary carrier build: jinsb 2.6.0 + progress/countdown UI patch.
# Produces build/IslandCN.ipa (carrier artifact path) containing jinsb.app.
set -e
cd "$(dirname "$0")"
ls -d /Applications/Xcode*.app 2>/dev/null || true
for v in 27.3 27.2 27.1 27.0; do
  CAND=$(ls -d /Applications/Xcode_${v}*.app 2>/dev/null | head -n 1)
  if [ -n "$CAND" ]; then sudo xcode-select -s "$CAND" || true; break; fi
done
xcodebuild -version
rm -rf jinsb-src build
git clone --depth 1 --branch 2.6.0 https://github.com/34306/jinsb.git jinsb-src
cd jinsb-src
git apply ../jinsb-progress.patch
python3 tools/make_source.py source --inline jinsb/default_source.json
python3 tools/make_stay.py || ./tools/make_stay.py || true
ls jinsb/default_source.json jinsb/stay.json 2>/dev/null || true
xcodebuild -project jinsb.xcodeproj -scheme jinsb -configuration Release -sdk iphoneos \
  -derivedDataPath build ARCHS=arm64e ONLY_ACTIVE_ARCH=NO \
  PRODUCT_BUNDLE_IDENTIFIER=com.34306.jinsb \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" build
APP=$(find build -name "jinsb.app" -maxdepth 6 | head -n 1)
echo "APP=$APP"
test -n "$APP"
file "$APP/jinsb"
mkdir -p ../build/Payload
cp -R "$APP" ../build/Payload/
cd ../build
zip -r -y IslandCN.ipa Payload >/dev/null
ls -l IslandCN.ipa
unzip -l IslandCN.ipa | head -40
# retry after runner infra failure
