#!/bin/bash
# Build the IslandCN IPA on a macOS GitHub Actions runner.
# Same pattern as Subway Tools: compile Swift directly with swiftc
# (no Xcode project), assemble Payload/IslandCN.app + the WidgetKit
# extension in PlugIns/, zip as an unsigned IPA.
set -e
cd "$(dirname "$0")"

echo "== 0. select Xcode (prefer 27.3 beta, then 27.2/27.1/27.0) =="
echo "Installed Xcode versions:"
ls -d /Applications/Xcode*.app 2>/dev/null || echo "(none found)"
XCODE_SEL=""
for v in 27.3 27.2 27.1 27.0; do
  CAND=$(ls -d /Applications/Xcode_${v}*.app 2>/dev/null | head -n 1)
  if [ -n "$CAND" ]; then XCODE_SEL="$CAND"; break; fi
done
if [ -n "$XCODE_SEL" ]; then
  echo "Selecting Xcode: $XCODE_SEL"
  sudo xcode-select -s "$XCODE_SEL" || echo "xcode-select failed; continuing with default Xcode"
else
  echo "No Xcode 27.x found; using default Xcode"
fi
echo "Xcode version:"; xcodebuild -version
echo "iOS SDK version:"; xcrun -sdk iphoneos --show-sdk-version

APP_DIR="build/Payload/IslandCN.app"
APPEX_DIR="$APP_DIR/PlugIns/IslandCNWidget.appex"
TARGET="arm64-apple-ios17.0"

echo "== 1. compile app =="
rm -rf build
mkdir -p "$APPEX_DIR"
# shared/IslandAttributes.swift is compiled into BOTH binaries:
# the app requests activities, the extension renders them.
xcrun -sdk iphoneos swiftc -target "$TARGET" -O -parse-as-library \
  -module-name IslandCN \
  -framework SwiftUI -framework ActivityKit \
  app/IslandCNApp.swift app/ContentView.swift app/ActivityManager.swift \
  shared/IslandAttributes.swift \
  -o "$APP_DIR/IslandCN"

echo "== 2. compile Live Activity widget extension =="
# -application-extension matches what Xcode passes for extension
# targets (extension-safe API enforcement). The @main WidgetBundle
# provides the entry point; no -e _NSExtensionMain (same as the
# proven Subway Tools build-65 appex recipe, plus the flag).
xcrun -sdk iphoneos swiftc -target "$TARGET" -O -parse-as-library -application-extension \
  -module-name IslandCNWidget \
  -framework SwiftUI -framework WidgetKit -framework ActivityKit \
  shared/IslandAttributes.swift widget/IslandCNWidgets.swift \
  -o "$APPEX_DIR/IslandCNWidget"

echo "== 3. bundle resources =="
cp app/Info.plist "$APP_DIR/Info.plist"
cp widget/Info.plist "$APPEX_DIR/Info.plist"
xcrun ibtool --compile "$APP_DIR/LaunchScreen.storyboardc" --sdk iphoneos app/LaunchScreen.storyboard
python3 -c "import base64; open('$APP_DIR/AppIcon60x60@2x.png','wb').write(base64.b64decode(open('app/icon-120.b64').read()))"
python3 -c "import base64; open('$APP_DIR/AppIcon60x60@3x.png','wb').write(base64.b64decode(open('app/icon-180.b64').read()))"
python3 -c "import base64; open('$APP_DIR/AppIcon1024.png','wb').write(base64.b64decode(open('app/icon-1024.b64').read()))"

echo "== 4. verify bundle (fail loudly if the appex is missing) =="
test -f "$APP_DIR/IslandCN" || { echo "ERROR: app binary missing" >&2; exit 1; }
test -f "$APPEX_DIR/IslandCNWidget" || { echo "ERROR: widget extension binary missing" >&2; exit 1; }
test -f "$APPEX_DIR/Info.plist" || { echo "ERROR: widget extension Info.plist missing" >&2; exit 1; }
file "$APP_DIR/IslandCN" "$APPEX_DIR/IslandCNWidget"
plutil -extract CFBundleIdentifier raw "$APP_DIR/Info.plist"
plutil -extract CFBundleIdentifier raw "$APPEX_DIR/Info.plist"
plutil -extract NSSupportsLiveActivities raw "$APP_DIR/Info.plist"
find "$APP_DIR" -type f | sort

echo "== 5. package IPA =="
cd build
zip -r -y "IslandCN.ipa" Payload
ls -l "IslandCN.ipa"
unzip -l "IslandCN.ipa"
# Final guard: the appex MUST be inside the IPA (Live Activities
# cannot work without it). Never ship an IPA missing the extension.
unzip -l "IslandCN.ipa" | grep -q "PlugIns/IslandCNWidget.appex/IslandCNWidget" \
  || { echo "ERROR: IslandCNWidget.appex missing from IPA" >&2; exit 1; }
echo "OK: IslandCN.ipa built with IslandCNWidget.appex inside"

