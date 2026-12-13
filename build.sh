#!/bin/bash
# TEMPORARY (one-off): build WCLab 2.0.3 as a universal iPhone+iPad app.
# IslandCN's workflow runs `bash build.sh` on push to main and publishes
# build/IslandCN.ipa as a release asset; this script puts the WCLab IPA
# at that path. Revert this file right after the build to restore IslandCN.
set -euo pipefail
cd "$(dirname "$0")"
ROOT="$PWD"

echo "== select Xcode (prefer 27.3 beta, then 27.2/27.1/27.0) =="
ls -d /Applications/Xcode*.app 2>/dev/null || echo "(none found)"
XCODE_SEL=""
for v in 27.3 27.2 27.1 27.0; do
  CAND=$(ls -d /Applications/Xcode_${v}*.app 2>/dev/null | head -n 1 || true)
  if [ -n "$CAND" ]; then XCODE_SEL="$CAND"; break; fi
done
if [ -n "$XCODE_SEL" ]; then
  echo "Selecting Xcode: $XCODE_SEL"
  sudo xcode-select -s "$XCODE_SEL" || echo "xcode-select failed; continuing with default Xcode"
fi
xcodebuild -version
xcrun -sdk iphoneos --show-sdk-version

echo "== clone WCLab upstream (pinned) =="
rm -rf wclab-src
git clone -q https://github.com/huami1314/WCLab wclab-src
cd wclab-src
git checkout -q b5674e015d2f13eba36f4f6632e4f9fef0b7b99e

echo "== apply iPad universal patch =="
git apply <<'PATCH_EOF'
diff --git a/Sources/Views/ContentView.swift b/Sources/Views/ContentView.swift
index c038aec..dd1409b 100644
--- a/Sources/Views/ContentView.swift
+++ b/Sources/Views/ContentView.swift
@@ -74,6 +74,7 @@ struct ContentView: View {
                 .tabItem { Label("About", systemImage: "info.circle") }
                 .tag(3)
         }
+        .wclabSidebarAdaptable()
         .environmentObject(store)
         .onOpenURL { url in
             // 从其它 App 分享进来的配置：载入后直接打开灰度配置页确认写入。
@@ -1031,3 +1032,15 @@ struct AccountPickerView: View {
         .navigationBarTitleDisplayMode(.inline)
     }
 }
+
+// iPad 大屏（iOS 18+）用可适配侧边栏的 TabView；iPhone 和低版本保持默认底栏。
+private extension View {
+    @ViewBuilder
+    func wclabSidebarAdaptable() -> some View {
+        if #available(iOS 18.0, *) {
+            self.tabViewStyle(.sidebarAdaptable)
+        } else {
+            self
+        }
+    }
+}
diff --git a/WCLab.xcodeproj/project.pbxproj b/WCLab.xcodeproj/project.pbxproj
index 5559bd1..1143c7a 100644
--- a/WCLab.xcodeproj/project.pbxproj
+++ b/WCLab.xcodeproj/project.pbxproj
@@ -446,6 +446,7 @@
 				INFOPLIST_KEY_UIFileSharingEnabled = YES;
 				INFOPLIST_KEY_UILaunchScreen_Generation = YES;
 				INFOPLIST_KEY_UISupportedInterfaceOrientations = UIInterfaceOrientationPortrait;
+				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
 				LD_RUNPATH_SEARCH_PATHS = (
 					"$(inherited)",
 					"@executable_path/Frameworks",
@@ -459,7 +460,7 @@
 				SWIFT_EMIT_LOC_STRINGS = YES;
 				SWIFT_OBJC_BRIDGING_HEADER = Sources/Bridge.h;
 				SWIFT_VERSION = 5.0;
-				TARGETED_DEVICE_FAMILY = 1;
+				TARGETED_DEVICE_FAMILY = "1,2";
 			};
 			name = Debug;
 		};
@@ -539,6 +540,7 @@
 				INFOPLIST_KEY_UIFileSharingEnabled = YES;
 				INFOPLIST_KEY_UILaunchScreen_Generation = YES;
 				INFOPLIST_KEY_UISupportedInterfaceOrientations = UIInterfaceOrientationPortrait;
+				INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad = "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight";
 				LD_RUNPATH_SEARCH_PATHS = (
 					"$(inherited)",
 					"@executable_path/Frameworks",
@@ -552,7 +554,7 @@
 				SWIFT_EMIT_LOC_STRINGS = YES;
 				SWIFT_OBJC_BRIDGING_HEADER = Sources/Bridge.h;
 				SWIFT_VERSION = 5.0;
-				TARGETED_DEVICE_FAMILY = 1;
+				TARGETED_DEVICE_FAMILY = "1,2";
 			};
 			name = Release;
 		};
diff --git a/project.yml b/project.yml
index 2692dc2..3c71c4e 100644
--- a/project.yml
+++ b/project.yml
@@ -33,7 +33,8 @@ targets:
         INFOPLIST_KEY_LSSupportsOpeningDocumentsInPlace: NO
         INFOPLIST_FILE: Info.plist
         INFOPLIST_KEY_UISupportedInterfaceOrientations: "UIInterfaceOrientationPortrait"
-        TARGETED_DEVICE_FAMILY: "1"
+        INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad: "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight"
+        TARGETED_DEVICE_FAMILY: "1,2"
         ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon
         # 微信 Brand_100（#07C160，深浅色相同）
         ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME: AccentColor
PATCH_EOF
git diff --stat

echo "== build unsigned =="
BUILD_NO="$(TZ=Asia/Shanghai date +%m%d%H%M)"
derived="$(mktemp -d)"
xcodebuild -quiet \
  -project WCLab.xcodeproj \
  -scheme WCLab \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$derived" \
  CURRENT_PROJECT_VERSION="$BUILD_NO" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  build
product="$derived/Build/Products/Release-iphoneos/WCLab.app"
test -d "$product"

echo "== verify Info.plist =="
/usr/libexec/PlistBuddy -c 'Print UIDeviceFamily' "$product/Info.plist"
/usr/libexec/PlistBuddy -c 'Print UISupportedInterfaceOrientations~ipad' "$product/Info.plist"
/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$product/Info.plist"
/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$product/Info.plist"

echo "== ad-hoc sign with App Group entitlements (same as upstream IPA) =="
stage="$(mktemp -d)"
mkdir -p "$stage/Payload"
cp -R "$product" "$stage/Payload/WCLab.app"
codesign -f -s - --entitlements WCLab.entitlements "$stage/Payload/WCLab.app"
codesign --verify --strict "$stage/Payload/WCLab.app"

mkdir -p "$ROOT/build"
(cd "$stage" && zip -qry "$ROOT/build/IslandCN.ipa" Payload)
ls -lh "$ROOT/build/IslandCN.ipa"
echo "WCLab iPad universal IPA written to build/IslandCN.ipa (workflow artifact/release path)"
