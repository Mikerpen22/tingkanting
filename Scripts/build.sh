#!/bin/sh
# Generates the Xcode project and builds the app for the simulator.
set -eu
cd "$(dirname "$0")/.."
xcodegen generate --quiet
xcodebuild -project TingKanTing.xcodeproj -scheme TingKanTing -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath .build/DerivedData -quiet ARCHS=arm64 build
