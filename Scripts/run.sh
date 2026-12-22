#!/bin/sh
# Builds and installs the app on one simulator: Scripts/run.sh <UDID>
set -eu
"$(dirname "$0")/build.sh"
xcrun simctl install "$1" "$(dirname "$0")/../.build/DerivedData/Build/Products/Debug-iphonesimulator/TingKanTing.app"
