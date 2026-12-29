#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

if [ ! -d HRVTracker.xcodeproj ]; then
  ./scripts/generate-project.sh
fi

destination="$(./scripts/select-ios-simulator.py)"

xcodebuild \
  -project HRVTracker.xcodeproj \
  -scheme HRVTracker \
  -destination "$destination" \
  test
