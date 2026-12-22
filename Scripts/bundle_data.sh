#!/bin/sh
# Refresh the data the app ships with. Run it before each release, from Taiwan: the police site refuses other places.
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
fresh="$root/.build/data"
bundled="$root/Packages/ScamKit/Sources/ScamKit/Resources"
dashboard="https://165dashboard.tw/CIB_DWS_API/api"

python3 "$root/Hosted/build.py" "$fresh"
curl -fsS "$dashboard/Dashboard/GetDailyFraudMethodRanking" -o "$fresh/daily.json"
curl -fsS "$dashboard/Dashboard/GetMonthlyFraudMethodRanking" -o "$fresh/monthly.json"
curl -fsS "$dashboard/CaseStudy/GetDailyCaseStudyList?date=$(TZ=Asia/Taipei date +%Y-%m-%dT00:00:00%%2B08:00)" -o "$fresh/cases.json"
for file in daily.json monthly.json cases.json; do cp "$fresh/$file" "$bundled/$file"; done
cp "$fresh"/blocklist-*.bin "$bundled/blocklist.bin"
cp "$root/Hosted/curated/breaches.json" "$bundled/breaches.json"
