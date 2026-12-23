#!/bin/sh
# Refresh the data the app ships with. Run it before each release, from Taiwan: the police site refuses other places.
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
fresh="$root/.build/data"
bundled="$root/Packages/ScamKit/Sources/ScamKit/Resources"
dashboard="https://165dashboard.tw/CIB_DWS_API/api"
published="https://mikerpen22.github.io/tingkanting/data"

rm -rf "$fresh" && mkdir -p "$fresh"
curl -fsS "$published/feed.json" -o "$fresh/feed.json"
blocklist=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["blocklist"])' "$fresh/feed.json")
curl -fsS "$published/blocklist-$blocklist.bin" -o "$fresh/blocklist.bin"
echo "$blocklist  $fresh/blocklist.bin" | shasum -a 256 -c -
python3 -c 'import json, sys; print(json.dumps(json.load(open(sys.argv[1]))["breaches"], ensure_ascii=False, indent=1))' "$fresh/feed.json" > "$fresh/breaches.json"
curl -fsS "$dashboard/Dashboard/GetDailyFraudMethodRanking" -o "$fresh/daily.json"
curl -fsS "$dashboard/Dashboard/GetMonthlyFraudMethodRanking" -o "$fresh/monthly.json"
curl -fsS "$dashboard/CaseStudy/GetDailyCaseStudyList?date=$(TZ=Asia/Taipei date +%Y-%m-%dT00:00:00%%2B08:00)" -o "$fresh/cases.json"
for file in daily.json monthly.json cases.json breaches.json blocklist.bin; do cp "$fresh/$file" "$bundled/$file"; done
