#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "XcodeGenが見つかりません。次のいずれかでインストールしてください:"
  echo "  brew install xcodegen"
  echo "  mint install yonaskolb/XcodeGen"
  exit 1
fi

xcodegen generate
echo "HRVTracker.xcodeproj を生成しました"
