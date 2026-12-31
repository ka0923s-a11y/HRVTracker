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
  -continueBuildingAfterErrors \
  -archivePath build/HRVTracker.xcarchive \
  -derivedDataPath build/DerivedData \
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

mkdir -p "$repo_root/build"
cp build/HRVTracker-unsigned.ipa "$repo_root/build/HRVTracker-unsigned.ipa"
echo "Unsigned IPA: build/HRVTracker-unsigned.ipa"
