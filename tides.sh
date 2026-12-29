#!/usr/bin/env bash
# High and low tide beside the clock: tides.sh STATION [LAST_YEAR]    then run install.sh again. Remove: tides.sh off
# STATION is a NOAA tide station (US): https://tidesandcurrents.noaa.gov/tide_predictions.html
# The times are fetched once and kept in ~/.config/clock-screensaver/tides.js; the clock itself never goes online.
set -eu
keep=~/.config/clock-screensaver/tides.js
if [ "${1:?station number or off}" = off ]; then rm -f "$keep"; echo "no tides"; exit 0; fi
last=${2:-$(($(date +%Y) + 1))}; mkdir -p "$(dirname "$keep")"; work=$(mktemp -d)
for year in $(seq "$(date +%Y)" "$last"); do
  curl -fsS -m 60 -o "$work/$year.json" "https://api.tidesandcurrents.noaa.gov/api/prod/datagetter?product=predictions&interval=hilo&datum=MLLW&units=english&time_zone=gmt&format=json&station=$1&begin_date=${year}0101&end_date=${year}1231"
done
python3 -I - "$work" > "$keep.new" <<'P'
import calendar
import json
import pathlib
import sys
import time

found = {}
for path in sorted(pathlib.Path(sys.argv[1]).glob("*.json")):
    for tide in json.loads(path.read_text())["predictions"]:
        found[calendar.timegm(time.strptime(tide["t"], "%Y-%m-%d %H:%M"))] = 1 if tide["type"] == "H" else 0
rows = [[when, high] for when, high in sorted(found.items()) if when > time.time() - 86400]
assert len(rows) > 10, "too few tides"
print(".pragma library\n// [seconds since 1970, 1 = high, 0 = low]\nvar list = " + json.dumps(rows, separators=(",", ":")) + ";")
P
mv "$keep.new" "$keep"; echo "saved $(grep -o '\[' "$keep" | wc -l) tides up to the end of $last"
