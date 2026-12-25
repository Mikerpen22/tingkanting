#!/bin/sh
# The check to run before calling a change done: the detector's, the data job's and its services' tests, and an app build with no warnings.
# CI names one part, so each can use its own runner: scripts, detector or app.
# Xcode only repeats warnings for files it recompiles, so delete .build/DerivedData for a full check.
set -eu
part="${1:-all}"
case $part in all | scripts | detector | app) ;; *) echo "error: no part called $part" >&2; exit 64 ;; esac
wants() { [ "$part" = all ] || [ "$part" = "$1" ]; }
root="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$root/.build"

if wants detector; then swift test --package-path "$root/Packages/ScamKit" >"$root/.build/tests.log" 2>&1 & tests=$!; fi
if wants app; then "$root/Scripts/build.sh" >"$root/.build/build.log" 2>&1 & build=$!; fi

failed=0
if wants scripts; then
  python3 "$root/Hosted/test_build.py" || failed=1
  python3 "$root/Hosted/test_claims.py" || failed=1
  python3 "$root/Hosted/test_cloudflare.py" || failed=1
  node --test --test-reporter dot "$root/Hosted/clock/worker.test.mjs" "$root/Hosted/database/worker.test.mjs" || failed=1
fi
if wants detector; then
  wait $tests || failed=1
  grep -E "✘|error:|Test run with" "$root/.build/tests.log" || true
fi
if wants app; then
  wait $build || failed=1
  if grep -E "(error|warning): " "$root/.build/build.log"; then failed=1; else echo "App and three extensions built without warnings"; fi
  if grep -q 'TARGETED_DEVICE_FAMILY = "1,2"' "$root/TingKanTing.xcodeproj/project.pbxproj"; then echo "error: a target also builds for iPad"; failed=1; fi
  copies=$(find "$root/.build/DerivedData/Build/Products/Debug-iphonesimulator/TingKanTing.app" -name blocklist.bin | wc -l)
  if [ "$copies" -ne 1 ]; then echo "error: the app holds $copies copies of the scam list"; failed=1; fi
fi
exit $failed
