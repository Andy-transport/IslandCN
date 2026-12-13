#!/bin/bash
# Temp: rebuild GlassAssistant Assets.car with new light/dark AppIcon,
# preserving the in-app native icons from the original catalog.
set -e
cd "$(dirname "$0")"

echo "== select Xcode =="
ls -d /Applications/Xcode*.app 2>/dev/null || true
XCODE_SEL=""
for v in 27.3 27.2 27.1 27.0; do
  CAND=$(ls -d /Applications/Xcode_${v}*.app 2>/dev/null | head -n 1)
  if [ -n "$CAND" ]; then XCODE_SEL="$CAND"; break; fi
done
if [ -n "$XCODE_SEL" ]; then
  sudo xcode-select -s "$XCODE_SEL" || true
fi
xcodebuild -version

rm -rf work build
mkdir -p work/extracted work/out build
python3 -c "import base64; open('work/orig-Assets.car','wb').write(base64.b64decode(open('glass-assets-car.b64').read()))"
python3 -c "import base64; open('work/icon-light.png','wb').write(base64.b64decode(open('glass-icon-light.b64').read()))"
python3 -c "import base64; open('work/icon-dark.png','wb').write(base64.b64decode(open('glass-icon-dark.b64').read()))"
ls -l work
xcrun assetutil --info work/orig-Assets.car > work/orig-info.json || true
python3 - <<'PY'
import json
try:
    data=json.load(open('work/orig-info.json'))
    names=sorted({str(x.get('Name')) for x in data if isinstance(x,dict)})
    print('orig asset names:', names)
except Exception as e:
    print('orig-info parse failed', e)
PY

cat > work/extractor.m <<'OBJC'
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ImageIO/ImageIO.h>

@interface CUINamedImage : NSObject
@property(readonly, nonatomic) double scale;
@property(readonly, nonatomic) struct CGImage *image;
- (NSInteger)idiom;
@end

@interface CUICatalog : NSObject
- (instancetype)initWithURL:(NSURL *)url error:(NSError **)error;
- (NSArray<NSString *> *)allImageNames;
- (NSArray *)imagesWithName:(NSString *)name;
@end

static BOOL writePNG(CGImageRef image, NSString *path) {
    NSURL *url = [NSURL fileURLWithPath:path];
    CGImageDestinationRef dest = CGImageDestinationCreateWithURL((__bridge CFURLRef)url, CFSTR("public.png"), 1, NULL);
    if (!dest) return NO;
    CGImageDestinationAddImage(dest, image, NULL);
    BOOL ok = CGImageDestinationFinalize(dest);
    CFRelease(dest);
    return ok;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 3) { NSLog(@"usage: extractor in.car outdir"); return 2; }
        NSString *inPath = [NSString stringWithUTF8String:argv[1]];
        NSString *outDir = [NSString stringWithUTF8String:argv[2]];
        [[NSFileManager defaultManager] createDirectoryAtPath:outDir withIntermediateDirectories:YES attributes:nil error:nil];
        NSError *error = nil;
        CUICatalog *catalog = [[CUICatalog alloc] initWithURL:[NSURL fileURLWithPath:inPath] error:&error];
        if (!catalog) { NSLog(@"CUICatalog failed: %@", error); return 1; }
        NSArray<NSString *> *names = [[catalog allImageNames] sortedArrayUsingSelector:@selector(compare:)];
        NSLog(@"allImageNames: %@", names);
        for (NSString *name in names) {
            NSArray *images = [catalog imagesWithName:name];
            NSInteger idx = 0;
            for (id obj in images) {
                CUINamedImage *named = (CUINamedImage *)obj;
                CGImageRef image = NULL;
                double scale = 1.0;
                NSInteger idiom = 0;
                @try { image = [named image]; } @catch (NSException *e) { NSLog(@"image failed %@ %@", name, e); }
                @try { scale = [named scale]; } @catch (NSException *e) {}
                @try { idiom = [named idiom]; } @catch (NSException *e) {}
                if (!image) { idx++; continue; }
                size_t w = CGImageGetWidth(image);
                size_t h = CGImageGetHeight(image);
                NSString *safe = [[name componentsSeparatedByCharactersInSet:[[NSCharacterSet alphanumericCharacterSet] invertedSet]] componentsJoinedByString:@"_"];
                NSString *file = [NSString stringWithFormat:@"%@__idiom%ld__scale%g__%ld.png", safe, (long)idiom, scale, (long)idx];
                NSString *path = [outDir stringByAppendingPathComponent:file];
                BOOL ok = writePNG(image, path);
                printf("%s\t%ld\t%g\t%zu\t%zu\t%s\t%d\n", [name UTF8String], (long)idiom, scale, w, h, [file UTF8String], ok ? 1 : 0);
                fflush(stdout);
                idx++;
            }
        }
    }
    return 0;
}
OBJC

echo "== compile extractor =="
clang -fobjc-arc -O2 work/extractor.m -o work/extractor \
  -framework Foundation -framework CoreGraphics -framework ImageIO \
  -F/System/Library/PrivateFrameworks -framework CoreUI

echo "== extract original assets =="
./work/extractor work/orig-Assets.car work/extracted > work/extracted.tsv
cat work/extracted.tsv
ls -l work/extracted

echo "== build xcassets =="
python3 - <<'PY'
import json, shutil
from pathlib import Path
root = Path('work')
assets = root / 'Assets.xcassets'
if assets.exists():
    shutil.rmtree(assets)
assets.mkdir(parents=True)
(assets / 'Contents.json').write_text(json.dumps({"info": {"author": "xcode", "version": 1}}))

# AppIcon light/dark
appicon = assets / 'AppIcon.appiconset'
appicon.mkdir()
shutil.copy2(root / 'icon-light.png', appicon / 'icon-light.png')
shutil.copy2(root / 'icon-dark.png', appicon / 'icon-dark.png')
(appicon / 'Contents.json').write_text(json.dumps({
    "images": [
        {"filename": "icon-light.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
        {"appearances": [{"appearance": "luminosity", "value": "dark"}],
         "filename": "icon-dark.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
    ],
    "info": {"author": "xcode", "version": 1},
}, indent=2))

# Preserve native icons
rows = []
for line in (root / 'extracted.tsv').read_text().splitlines():
    parts = line.split('\t')
    if len(parts) != 7 or parts[6] != '1':
        continue
    name, idiom, scale, w, h, file, ok = parts
    rows.append((name, int(idiom), float(scale), int(w), int(h), file))
print('extracted rows:', rows)
native = ['QQNativeIcon', 'WeChatNativeIcon', 'JDNativeIcon', 'WeiboNativeIcon', 'TaobaoNativeIcon']
idiom_names = {0: 'universal', 1: 'iphone', 2: 'ipad'}
for name in native:
    candidates = [r for r in rows if r[0] == name]
    if not candidates:
        raise SystemExit(f'missing extracted native icon: {name}')
    imageset = assets / f'{name}.imageset'
    imageset.mkdir()
    entries = []
    # one entry per idiom, largest rendition wins
    by_idiom = {}
    for r in candidates:
        idiom = r[1] if r[1] in idiom_names else 0
        if idiom not in by_idiom or r[3] * r[4] > by_idiom[idiom][3] * by_idiom[idiom][4]:
            by_idiom[idiom] = r
    for idiom, r in sorted(by_idiom.items()):
        src = root / 'extracted' / r[5]
        dst_name = f'{name}-{idiom_names[idiom]}.png'
        shutil.copy2(src, imageset / dst_name)
        scale = r[2] if r[2] > 0 else 1.0
        scale_str = f'{scale:g}x'
        entries.append({"filename": dst_name, "idiom": idiom_names[idiom], "scale": scale_str})
    (imageset / 'Contents.json').write_text(json.dumps({
        "images": entries,
        "info": {"author": "xcode", "version": 1},
    }, indent=2))
    print(name, entries)
PY
find work/Assets.xcassets -type f | sort

echo "== actool compile =="
xcrun actool work/Assets.xcassets \
  --compile work/out \
  --platform iphoneos \
  --minimum-deployment-target 26.0 \
  --target-device iphone \
  --target-device ipad \
  --app-icon AppIcon \
  --enable-on-demand-resources NO \
  --compress-pngs \
  --output-partial-info-plist work/out/partial.plist \
  --output-format human-readable-text \
  --notices --warnings
ls -l work/out
plutil -p work/out/partial.plist || true

echo "== verify new catalog =="
xcrun assetutil --info work/out/Assets.car > work/out/new-info.json
python3 - <<'PY'
import json
data = json.load(open('work/out/new-info.json'))
names = sorted({str(x.get('Name')) for x in data if isinstance(x, dict)})
print('new asset names:', names)
required = ['AppIcon', 'QQNativeIcon', 'WeChatNativeIcon', 'JDNativeIcon', 'WeiboNativeIcon', 'TaobaoNativeIcon']
missing = [n for n in required if n not in names]
if missing:
    raise SystemExit(f'missing in new catalog: {missing}')
for x in data:
    if isinstance(x, dict) and x.get('Name') == 'AppIcon':
        print('AppIcon entry:', {k: x.get(k) for k in sorted(x) if k in ('Name','AssetType','Scale','Idiom','Appearance','PixelWidth','PixelHeight','DisplayGamut','Compression')})
PY
cp work/extracted.tsv work/out/extracted.tsv
cp work/orig-info.json work/out/orig-info.json || true

echo "== package =="
cd work/out
zip -r ../../build/IslandCN.ipa Assets.car partial.plist new-info.json extracted.tsv orig-info.json AppIcon*.png 2>/dev/null || zip -r ../../build/IslandCN.ipa .
cd ../..
unzip -l build/IslandCN.ipa
ls -l build/IslandCN.ipa
echo "OK glass icon catalog built"
