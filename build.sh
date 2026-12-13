#!/bin/bash
# Temporary carrier build: RedGlassSwitch (anothermio-pixel/RedGlassSwitch-build-116,
# GPL-3.0) rebuilt as iPhone+iPad universal. Output must be build/IslandCN.ipa
# because IslandCN's workflow uploads that path as the release asset.
set -e
cd "$(dirname "$0")"
echo "Xcode:"; xcodebuild -version
ls -d /Applications/Xcode*.app 2>/dev/null || true

rm -rf rg-src build
git clone https://github.com/anothermio-pixel/RedGlassSwitch-build-116.git rg-src
cd rg-src
git checkout 71f56c618189d2292218b51777bd234ab1ede25c
cd ..

python3 <<'PYEOF'
import pathlib, sys
def patch(path, old, new, count=1):
    p = pathlib.Path(path); s = p.read_text()
    n = s.count(old)
    if n != count:
        print(f"PATCH FAIL {path}: found {n}, expected {count}: {old[:80]!r}"); sys.exit(1)
    p.write_text(s.replace(old, new)); print(f"patched {path}")

yml = "rg-src/native/RedGlassSwitch/project.yml"
patch(yml, "TARGETED_DEVICE_FAMILY: '1'", "TARGETED_DEVICE_FAMILY: '1,2'")
patch(yml,
  "INFOPLIST_KEY_UISupportedInterfaceOrientations: UIInterfaceOrientationPortrait",
  "INFOPLIST_KEY_UISupportedInterfaceOrientations: UIInterfaceOrientationPortrait\n"
  "        INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad: 'UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight'")

m = "rg-src/native/RedGlassSwitch/Sources/RGSwitch.m"
# Allow iPad hardware identifiers in execute gate
patch(m, '![machine hasPrefix:@"iPhone"]',
         '(![machine hasPrefix:@"iPhone"] && ![machine hasPrefix:@"iPad"])')
# Model-name fallback: iPad models are not in phone-profile deviceModelNames;
# fall back to the hardware identifier itself instead of erroring.
# Unknown iPhone models keep the original rejection (core test asserts it).
patch(m,
  '    if(![name isKindOfClass:NSString.class] || ![name length] || [name length]>64) {',
  '    if((![name isKindOfClass:NSString.class] || ![name length] || [name length]>64) && [machine hasPrefix:@"iPad"] && [machine length] && [machine length]<=64) return machine;\n'
  '    if(![name isKindOfClass:NSString.class] || ![name length] || [name length]>64) {')
print("all patches applied")
PYEOF

grep -q "TARGETED_DEVICE_FAMILY: '1,2'" rg-src/native/RedGlassSwitch/project.yml
grep -q "UISupportedInterfaceOrientations_iPad" rg-src/native/RedGlassSwitch/project.yml
grep -q 'hasPrefix:@"iPad"' rg-src/native/RedGlassSwitch/Sources/RGSwitch.m
echo "patch grep verification OK"


echo "== replace AppIcon (light/dark) =="
ICONDIR=rg-src/native/RedGlassSwitch/Resources/Assets.xcassets/AppIcon.appiconset
python3 -c "import base64; open('$ICONDIR/AppIcon.png','wb').write(base64.b64decode(open('rg-icon-light.b64').read()))"
python3 -c "import base64; open('$ICONDIR/AppIcon-Dark.png','wb').write(base64.b64decode(open('rg-icon-dark.b64').read()))"
cat > "$ICONDIR/Contents.json" <<'JSONEOF'
{
  "images": [
    {
      "filename": "AppIcon.png",
      "idiom": "universal",
      "platform": "ios",
      "size": "1024x1024"
    },
    {
      "appearances": [
        {
          "appearance": "luminosity",
          "value": "dark"
        }
      ],
      "filename": "AppIcon-Dark.png",
      "idiom": "universal",
      "platform": "ios",
      "size": "1024x1024"
    }
  ],
  "info": {
    "author": "xcode",
    "version": 1
  }
}
JSONEOF
echo "cfd90be47f540d633430d6fb9d7de8e2c5b5b491324d3f7ac3b1b4f601252549  $ICONDIR/AppIcon.png" | shasum -a 256 -c -
echo "632e56a461cd29fb0af66b8a3176caaad402e1fb04a89c7341f758d38979211b  $ICONDIR/AppIcon-Dark.png" | shasum -a 256 -c -
cat "$ICONDIR/Contents.json"

echo "== core tests (macOS) =="
mkdir -p build
xcrun clang -fobjc-arc -DRG_TESTING -framework Foundation -lz \
  -I rg-src/native/RedGlassSwitch/Sources \
  rg-src/native/RedGlassSwitch/Sources/RGMMKV.m rg-src/native/RedGlassSwitch/Sources/RGSwitch.m \
  rg-src/native/RedGlassSwitch/Sources/RGAppInfo.m rg-src/native/RedGlassSwitch/Sources/RGCompatibility.m \
  rg-src/native/RedGlassSwitch/Tests/CoreTests.m -o build/core-tests
build/core-tests "$RUNNER_TEMP/redglass-tests" \
  rg-src/native/RedGlassSwitch/Resources/activation-profile.json \
  rg-src/native/RedGlassSwitch/Resources/phone-profile.json
echo "core tests passed"

echo "== xcodegen + build =="
command -v xcodegen >/dev/null || brew install xcodegen
(cd rg-src/native/RedGlassSwitch && xcodegen generate)
xcodebuild -project rg-src/native/RedGlassSwitch/RedGlassSwitch.xcodeproj \
  -scheme RedGlassSwitch -sdk iphoneos -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath build/ios \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build

echo "== package =="
mkdir -p build/unsigned/Payload
cp -R build/ios/Build/Products/Release-iphoneos/RedGlassSwitch.app build/unsigned/Payload/
APP=build/unsigned/Payload/RedGlassSwitch.app
codesign --force --sign - "$APP" || true
python3 <<'PYEOF'
import plistlib, sys
d = plistlib.load(open("build/unsigned/Payload/RedGlassSwitch.app/Info.plist","rb"))
print("UIDeviceFamily", d.get("UIDeviceFamily"))
print("BundleID", d.get("CFBundleIdentifier"), "Name", d.get("CFBundleDisplayName"), "Version", d.get("CFBundleShortVersionString"))
print("iPad orientations", d.get("UISupportedInterfaceOrientations~ipad"))
print("iPhone orientations", d.get("UISupportedInterfaceOrientations"))
assert d.get("UIDeviceFamily") == [1,2], "device family not universal"
assert d.get("CFBundleIdentifier") == "dev.redglass.switch"
assert len(d.get("UISupportedInterfaceOrientations~ipad") or []) == 4, "iPad orientations missing"
print("Info.plist verification OK")
PYEOF
(cd build/unsigned && zip -qry ../IslandCN.ipa Payload)
ls -l build/IslandCN.ipa
unzip -l build/IslandCN.ipa | head -30
echo "OK: RedGlass universal IPA built at build/IslandCN.ipa"

echo "== iPad simulator verification =="
set +e
SIM_OK=0
xcodebuild -project rg-src/native/RedGlassSwitch/RedGlassSwitch.xcodeproj \
  -scheme RedGlassSwitch -sdk iphonesimulator -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build/sim \
  CODE_SIGNING_ALLOWED=NO build > build/sim-build.log 2>&1
SIMAPP=$(find build/sim/Build/Products -name "RedGlassSwitch.app" -maxdepth 3 | head -1)
echo "sim app: $SIMAPP"
xcrun simctl list devices available | grep -i ipad | head -5
UDID=$(xcrun simctl list devices available | grep -i "iPad" | grep -oE "[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}" | head -1)
echo "iPad simulator UDID: $UDID"
mkdir -p sim-shots
if [ -n "$SIMAPP" ] && [ -n "$UDID" ]; then
  xcrun simctl boot "$UDID" 2>/dev/null
  xcrun simctl bootstatus "$UDID" -b
  xcrun simctl install "$UDID" "$SIMAPP" && echo "install OK"
  xcrun simctl launch "$UDID" dev.redglass.switch && echo "launch OK"
  sleep 5
  xcrun simctl spawn "$UDID" launchctl list | grep -i redglass
  xcrun simctl io "$UDID" screenshot sim-shots/ipad-portrait.png && echo "screenshot OK"
  ls -l sim-shots/
  [ -s sim-shots/ipad-portrait.png ] && SIM_OK=1
fi
echo "SIM_OK=$SIM_OK" > sim-shots/status.txt
tail -20 build/sim-build.log >> sim-shots/status.txt 2>/dev/null
git config user.email "ci@local"; git config user.name "ci"
git checkout -B rg-sim-shots
git add -f sim-shots
git commit -m "RedGlass iPad simulator verification screenshots" || true
git push -f origin rg-sim-shots || echo "screenshot push failed"
set -e
echo "simulator verification done SIM_OK=$SIM_OK"
