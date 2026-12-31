#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
repo_root=$(pwd)

workdir=$(mktemp -d "${TMPDIR:-/tmp}/hrvtracker-ipa.XXXXXX")
cleanup() {
  rm -rf "$workdir"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

mkdir "$workdir/source"
tar \
  --exclude='.git' \
  --exclude='./.git' \
  --exclude='.build' \
  --exclude='./.build' \
  --exclude='.swiftpm' \
  --exclude='./.swiftpm' \
  --exclude='build' \
  --exclude='./build' \
  --exclude='DerivedData' \
  --exclude='./DerivedData' \
  --exclude='HRVTracker.xcodeproj' \
  --exclude='./HRVTracker.xcodeproj' \
  -cf "$workdir/source.tar" .
tar -xf "$workdir/source.tar" -C "$workdir/source"

cd "$workdir/source"
./scripts/generate-project.sh

xcodebuild \
  -project HRVTracker.xcodeproj \
  -scheme HRVTracker \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath build/HRVTracker.xcarchive \
  -derivedDataPath build/DerivedData \
  archive \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY=""

app_path="build/HRVTracker.xcarchive/Products/Applications/HRVTracker.app"
test -d "$app_path"

sign_for_resigning() {
  bundle="$1"
  entitlements="$2"
  test -d "$bundle"
  /usr/bin/codesign \
    --force \
    --sign - \
    --timestamp=none \
    --generate-entitlement-der \
    --entitlements "$entitlements" \
    "$bundle"
}

assert_entitlement() {
  bundle="$1"
  key="$2"
  /usr/bin/codesign -d --entitlements - --xml "$bundle" 2>/dev/null | grep -q "<key>$key</key>"
}

complications_path="$app_path/PlugIns/HRVTrackerWatch.app/PlugIns/HRVTrackerComplications.appex"
watch_app_path="$app_path/PlugIns/HRVTrackerWatch.app"
widgets_path="$app_path/PlugIns/HRVTrackerWidgets.appex"

sign_for_resigning "$complications_path" "Extensions/WatchComplications/HRVTrackerComplications.entitlements"
sign_for_resigning "$watch_app_path" "Apps/watchOS/HRVTrackerWatch.entitlements"
sign_for_resigning "$widgets_path" "Extensions/iOSWidgets/HRVTrackerWidgets.entitlements"
sign_for_resigning "$app_path" "Apps/iOS/HRVTracker.entitlements"

assert_entitlement "$app_path" "com.apple.developer.healthkit"
assert_entitlement "$app_path" "com.apple.security.application-groups"
assert_entitlement "$widgets_path" "com.apple.developer.healthkit"
assert_entitlement "$watch_app_path" "com.apple.developer.healthkit"
assert_entitlement "$complications_path" "com.apple.security.application-groups"

mkdir -p build/ipa/Payload
cp -R "$app_path" build/ipa/Payload/
(cd build/ipa && zip -qry ../HRVTracker-unsigned.ipa Payload)
test -s build/HRVTracker-unsigned.ipa

mkdir -p "$repo_root/build"
cp build/HRVTracker-unsigned.ipa "$repo_root/build/HRVTracker-unsigned.ipa"
echo "Unsigned IPA: build/HRVTracker-unsigned.ipa"
