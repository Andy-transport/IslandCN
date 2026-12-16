#!/bin/bash
# Temporary CI build: GlassForSlabs 2.0 iPad universal.
set -exuo pipefail
cd "$(dirname "$0")"
echo "== select Xcode =="
ls -d /Applications/Xcode*.app 2>/dev/null || true
for v in 27.3 27.2 27.1 27.0 26.0; do
  CAND=$(ls -d /Applications/Xcode_${v}*.app 2>/dev/null | head -n 1 || true)
  if [ -n "$CAND" ]; then sudo xcode-select -s "$CAND" || true; break; fi
done
xcodebuild -version

echo "== clone GlassForSlabs =="
rm -rf glass-src build
git clone -q https://github.com/VincentGan260/GlassForSlabs.git glass-src
cd glass-src
git checkout -q 37ea904d1261bc4a3b121de56f1a9d677130d0a1

echo "== patch for iPad universal =="
python3 - <<'PY'
import plistlib
from pathlib import Path
p = Path("Resources/Info.plist")
info = plistlib.loads(p.read_bytes())
info["UIDeviceFamily"] = [1, 2]
info["UISupportedInterfaceOrientations~ipad"] = [
    "UIInterfaceOrientationPortrait",
    "UIInterfaceOrientationPortraitUpsideDown",
    "UIInterfaceOrientationLandscapeLeft",
    "UIInterfaceOrientationLandscapeRight",
]
info["CFBundleVersion"] = "9"
info["CFBundleIcons~ipad"] = {"CFBundlePrimaryIcon": {
    "CFBundleIconFiles": ["AppIcon60x60", "AppIcon76x76"],
    "CFBundleIconName": "AppIcon",
}}
p.write_bytes(plistlib.dumps(info))
print("Info.plist patched")

s = Path("scripts/build.sh"); t = s.read_text()
assert "export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer" in t
t = t.replace("export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer",
              'export DEVELOPER_DIR="$(xcode-select -p)"')
anchor = 'cp Resources/Assets.xcassets/AppIcon.appiconset/icon-180.png "$APP/AppIcon60x60@3x.png"'
assert anchor in t
t = t.replace(anchor, anchor + '\ncp Resources/Assets.xcassets/AppIcon.appiconset/icon-152.png "$APP/AppIcon76x76@2x~ipad.png"')
s.write_text(t)
print("build.sh patched")
PY

echo "== build =="
zsh scripts/build.sh
cd ..
ls -l *.ipa
mkdir -p build
cp "直板也要玻璃_2.0.ipa" build/IslandCN.ipa
python3 - <<'PY'
import zipfile, plistlib
with zipfile.ZipFile("build/IslandCN.ipa") as z:
    assert z.testzip() is None
    app = [n for n in z.namelist() if n.endswith(".app/Info.plist")][0]
    info = plistlib.loads(z.read(app))
    print(info["CFBundleDisplayName"], info["CFBundleIdentifier"],
          info["CFBundleShortVersionString"], info["CFBundleVersion"],
          info["UIDeviceFamily"], info["MinimumOSVersion"])
    assert info["UIDeviceFamily"] == [1, 2]
    assert len(info["UISupportedInterfaceOrientations~ipad"]) == 4
    assert "CFBundleIcons~ipad" in info
print("verified")
PY
echo "OK GlassForSlabs iPad universal packaged as build/IslandCN.ipa"
