#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

pbxproj="HRVTracker.xcodeproj/project.pbxproj"
# project.ymlが新しい場合だけ再生成し、Xcode上の署名設定を不用意に消さない。
if [ ! -f "$pbxproj" ] || [ project.yml -nt "$pbxproj" ]; then
  ./scripts/generate-project.sh
fi

rm -rf build/HRVTracker.xcarchive build/ipa build/HRVTracker-unsigned.ipa

xcodebuild \
  -project HRVTracker.xcodeproj \
  -scheme HRVTracker \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath build/HRVTracker.xcarchive \
  archive \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY=""

app_path="build/HRVTracker.xcarchive/Products/Applications/HRVTracker.app"
test -d "$app_path"
mkdir -p build/ipa/Payload
cp -R "$app_path" build/ipa/Payload/
(cd build/ipa && zip -qry ../HRVTracker-unsigned.ipa Payload)
test -s build/HRVTracker-unsigned.ipa

echo "Unsigned IPA: build/HRVTracker-unsigned.ipa"
