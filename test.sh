#!/usr/bin/env bash
# Shows the installed clock on an invisible screen: test.sh out.png    Prints errors and the processor time. Needs xvfb and ffmpeg.
set -eu
out=$(realpath "${1:?picture}"); log=$(mktemp); greet=$(ls /usr/lib/*/libexec/kscreenlocker_greet | head -1)
export out log greet; PATH=$PATH:~/tools
env -u WAYLAND_DISPLAY QT_QPA_PLATFORM=xcb xvfb-run -a -s "-screen 0 1920x1080x24" bash -c '
"$greet" --testing > "$log" 2>&1 & p=$!; sleep 6
a=$(awk "{print \$14+\$15}" /proc/$p/stat); sleep 6; b=$(awk "{print \$14+\$15}" /proc/$p/stat); echo "$(((b-a)/6))% of a core"
ffmpeg -loglevel error -y -f x11grab -video_size 1920x1080 -i "$DISPLAY" -frames:v 1 -update 1 "$out"; kill $p'
if grep -E 'QML|Error' "$log"; then exit 1; fi; echo "no errors"
