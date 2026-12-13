#!/bin/bash
# Temporary build: RedGlass universal (iPhone+iPad) renamed "Rednote Liquid Glass".
# Clones upstream at pinned commit, applies patches, builds unsigned IPA as build/IslandCN.ipa
set -e
cd "$(dirname "$0")"
echo "Xcode:"; xcodebuild -version
rm -rf rg-src build
git clone -q https://github.com/anothermio-pixel/RedGlassSwitch-build-116.git rg-src
cd rg-src
git checkout -q 71f56c618189d2292218b51777bd234ab1ede25c
python3 - <<'PY'
import json, pathlib, sys
def patch(path, pairs):
    p = pathlib.Path(path); s = p.read_text()
    for old, new in pairs:
        if old not in s:
            print(f"PATCH MISS in {path}: {old[:80]}"); sys.exit(1)
        s = s.replace(old, new, 1)
    p.write_text(s); print("patched", path)

patch("native/RedGlassSwitch/project.yml", [
    ("INFOPLIST_KEY_CFBundleDisplayName: RedGlass",
     "INFOPLIST_KEY_CFBundleDisplayName: 'Rednote Liquid Glass'"),
    ("TARGETED_DEVICE_FAMILY: '1'", "TARGETED_DEVICE_FAMILY: '1,2'"),
    ("INFOPLIST_KEY_UISupportedInterfaceOrientations: UIInterfaceOrientationPortrait",
     "INFOPLIST_KEY_UISupportedInterfaceOrientations: UIInterfaceOrientationPortrait\n"
     "        INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad: 'UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight'"),
])
patch("native/RedGlassSwitch/Sources/RGSwitch.m", [
    ('!machine.length || ![machine hasPrefix:@"iPhone"] || machine.length > 64',
     '!machine.length || (![machine hasPrefix:@"iPhone"] && ![machine hasPrefix:@"iPad"]) || machine.length > 64'),
    ("""    if(![name isKindOfClass:NSString.class] || ![name length] || [name length]>64) {
        if(error)*error=RGSwitchError(@"尚未确认此硬件在小红书 9.58 中的机型名称映射；拒绝仅凭硬件编号宣称已匹配");return nil;
    }""",
     """    if(![name isKindOfClass:NSString.class] || ![name length] || [name length]>64) {
        if([machine hasPrefix:@"iPad"]) return machine;
        if(error)*error=RGSwitchError(@"尚未确认此硬件在小红书 9.58 中的机型名称映射；拒绝仅凭硬件编号宣称已匹配");return nil;
    }"""),
])
patch("native/RedGlassSwitch/Sources/RGDashboard.m", [
    ('@"REDGLASS  /  %@"', '@"REDNOTE LIQUID GLASS  /  %@"'),
    ('stringWithFormat:@"RedGlass %@"', 'stringWithFormat:@"Rednote Liquid Glass %@"'),
])
# Icon set: light + dark appearance
iconset = pathlib.Path("native/RedGlassSwitch/Resources/Assets.xcassets/AppIcon.appiconset")
contents = {"images": [
    {"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
    {"appearances": [{"appearance": "luminosity", "value": "dark"}],
     "filename": "AppIcon-Dark.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
], "info": {"author": "xcode", "version": 1}}
(iconset / "Contents.json").write_text(json.dumps(contents, indent=2))
print("icon Contents.json written")
PY
python3 -c "import base64;open('native/RedGlassSwitch/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png','wb').write(base64.b64decode(open('../rg-icon-light.b64').read()))"
python3 -c "import base64;open('native/RedGlassSwitch/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-Dark.png','wb').write(base64.b64decode(open('../rg-icon-dark.b64').read()))"
echo "== icon sha256 check =="
echo "cfd90be47f540d633430d6fb9d7de8e2c5b5b491324d3f7ac3b1b4f601252549  native/RedGlassSwitch/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png" | shasum -a 256 -c -
echo "632e56a461cd29fb0af66b8a3176caaad402e1fb04a89c7341f758d38979211b  native/RedGlassSwitch/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-Dark.png" | shasum -a 256 -c -
grep -n "CFBundleDisplayName\|TARGETED_DEVICE_FAMILY\|Orientations_iPad" native/RedGlassSwitch/project.yml
grep -n "Rednote Liquid Glass\|REDNOTE" native/RedGlassSwitch/Sources/RGDashboard.m
echo "== core tests =="
mkdir -p build
xcrun clang -fobjc-arc -DRG_TESTING -framework Foundation -lz \
  -I native/RedGlassSwitch/Sources \
  native/RedGlassSwitch/Sources/RGMMKV.m native/RedGlassSwitch/Sources/RGSwitch.m \
  native/RedGlassSwitch/Sources/RGAppInfo.m native/RedGlassSwitch/Sources/RGCompatibility.m \
  native/RedGlassSwitch/Tests/CoreTests.m -o build/core-tests
build/core-tests "$RUNNER_TEMP/redglass-tests" native/RedGlassSwitch/Resources/activation-profile.json native/RedGlassSwitch/Resources/phone-profile.json
echo "== xcodegen + build =="
command -v xcodegen >/dev/null || brew install xcodegen
cd native/RedGlassSwitch
xcodegen generate
cd ../..
xcodebuild -project native/RedGlassSwitch/RedGlassSwitch.xcodeproj \
  -scheme RedGlassSwitch -sdk iphoneos -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath build/ios \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
APP=build/ios/Build/Products/Release-iphoneos/RedGlassSwitch.app
test -d "$APP"
plutil -extract CFBundleDisplayName raw "$APP/Info.plist"
plutil -extract CFBundleIdentifier raw "$APP/Info.plist"
plutil -extract UIDeviceFamily json -o - "$APP/Info.plist"
cd ..
mkdir -p build/Payload
cp -R "rg-src/$APP" build/Payload/
cd build
zip -qry IslandCN.ipa Payload
ls -l IslandCN.ipa
unzip -l IslandCN.ipa | head -30
