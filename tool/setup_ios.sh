#!/usr/bin/env bash
# Creates the iOS project with `flutter create` and applies Backseat's settings.
# Safe to run more than once. Runs on the Mac build machine (Codemagic).
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE_ID="app.backseat.nav"
PLIST="ios/Runner/Info.plist"
PBX="ios/Runner.xcodeproj/project.pbxproj"
PB=/usr/libexec/PlistBuddy

flutter config --enable-swift-package-manager
flutter create --platforms=ios --org app.backseat --project-name backseat . >/dev/null
# flutter create adds a counter-app sample test that does not apply here.
git ls-files --error-unmatch test/widget_test.dart >/dev/null 2>&1 || rm -f test/widget_test.dart

# Bundle id and minimum iOS (the Navigation SDK needs iOS 17).
sed -i '' -E "s/PRODUCT_BUNDLE_IDENTIFIER = app\.backseat\.backseat/PRODUCT_BUNDLE_IDENTIFIER = ${BUNDLE_ID}/g" "$PBX"
sed -i '' -E "s/IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;/IPHONEOS_DEPLOYMENT_TARGET = 17.0;/g" "$PBX"
# iPhone only: a phone navigation app, and it spares us iPad store screenshots.
sed -i '' -E 's/TARGETED_DEVICE_FAMILY = "1,2";/TARGETED_DEVICE_FAMILY = 1;/g' "$PBX"

# Maps key loader.
cp tool/ios/AppDelegate.swift ios/Runner/AppDelegate.swift

set_string() { $PB -c "Delete :$1" "$PLIST" 2>/dev/null || true; $PB -c "Add :$1 string $2" "$PLIST"; }
set_string CFBundleDisplayName "Backseat"
set_string DART_DEFINES '$(DART_DEFINES)'
set_string NSLocationWhenInUseUsageDescription "Backseat uses your location to give turn-by-turn directions."
set_string NSLocationAlwaysAndWhenInUseUsageDescription "Backseat keeps giving directions while the screen is off."
set_string NSMotionUsageDescription "Motion data helps keep your position accurate while navigating."
$PB -c "Delete :ITSAppUsesNonExemptEncryption" "$PLIST" 2>/dev/null || true
$PB -c "Add :ITSAppUsesNonExemptEncryption bool false" "$PLIST"

# Keep guiding and talking in the background.
$PB -c "Delete :UIBackgroundModes" "$PLIST" 2>/dev/null || true
$PB -c "Add :UIBackgroundModes array" "$PLIST"
$PB -c "Add :UIBackgroundModes:0 string location" "$PLIST"
$PB -c "Add :UIBackgroundModes:1 string audio" "$PLIST"

# App icon: one 1024 px image, Xcode makes the other sizes.
ICONSET="ios/Runner/Assets.xcassets/AppIcon.appiconset"
rm -rf "$ICONSET" && mkdir -p "$ICONSET"
cp tool/icon/icon_1024.png "$ICONSET/icon_1024.png"
cat > "$ICONSET/Contents.json" <<'JSON'
{"images":[{"filename":"icon_1024.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}
JSON

grep -c "${BUNDLE_ID};" "$PBX" >/dev/null || { echo "bundle id not set"; exit 1; }
echo "iOS project ready: ${BUNDLE_ID}, iOS 17.0"
