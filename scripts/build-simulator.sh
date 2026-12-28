#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

if [ ! -d HRVTracker.xcodeproj ]; then
  ./scripts/generate-project.sh
fi

xcodebuild \
  -project HRVTracker.xcodeproj \
  -scheme HRVTracker \
  -destination 'generic/platform=iOS Simulator' \
  -configuration Debug \
  build
