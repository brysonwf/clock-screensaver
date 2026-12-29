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
curl -fsS -m 60 -o "$work/place" "https://api.tidesandcurrents.noaa.gov/mdapi/prod/webapi/stations/$1.json"
python3 -I - "$work" > "$keep.new" <<'P'
import calendar
import json
import math
import pathlib
import sys
import time

found = {}
for path in sorted(pathlib.Path(sys.argv[1]).glob("*.json")):
    for tide in json.loads(path.read_text())["predictions"]:
        found[calendar.timegm(time.strptime(tide["t"], "%Y-%m-%d %H:%M"))] = (1 if tide["type"] == "H" else 0, round(float(tide["v"]), 2))
rows = [[when, high, height] for when, (high, height) in sorted(found.items()) if when > time.time() - 86400]
assert len(rows) > 10, "too few tides"
print(".pragma library\n// [seconds since 1970, 1 = high, 0 = low, height in feet]\nvar list = " + json.dumps(rows, separators=(",", ":")) + ";")

# Sunrise and sunset at the station, good to a few minutes (NOAA's short formula).
place = json.loads((pathlib.Path(sys.argv[1]) / "place").read_text())["stations"][0]
north, east = math.radians(place["lat"]), place["lng"]
sun = []
for day in range(int(rows[0][0] // 86400), int(rows[-1][0] // 86400) + 1):
    a = 2 * math.pi * (time.gmtime(day * 86400).tm_yday - 1 - east / 360) / 365
    late = 229.18 * (0.000075 + 0.001868 * math.cos(a) - 0.032077 * math.sin(a) - 0.014615 * math.cos(2 * a) - 0.040849 * math.sin(2 * a))
    tilt = (0.006918 - 0.399912 * math.cos(a) + 0.070257 * math.sin(a) - 0.006758 * math.cos(2 * a) + 0.000907 * math.sin(2 * a)
            - 0.002697 * math.cos(3 * a) + 0.00148 * math.sin(3 * a))
    half = math.cos(math.radians(90.833)) / (math.cos(north) * math.cos(tilt)) - math.tan(north) * math.tan(tilt)
    if abs(half) < 1:
        noon, half = 720 - 4 * east - late, 4 * math.degrees(math.acos(half))
        sun.append([round(day * 86400 + (noon - half) * 60), round(day * 86400 + (noon + half) * 60)])
print("// [sunrise, sunset]\nvar sun = " + json.dumps(sun, separators=(",", ":")) + ";")
P
mv "$keep.new" "$keep"; echo "saved $(grep '^var list' "$keep" | grep -o '\[' | wc -l) tides up to the end of $last"
