#!/usr/bin/env bash
# A picture or a film of the clock in this folder on an invisible screen. Installs nothing and does not touch the lock screen.
# preview.sh out.png --at "2026-12-28 20:33"     preview.sh out.mp4 --seconds 15     Everything else: preview.py. Needs xvfb, ffmpeg, python3-pyqt5.qtquick
set -eu
export PATH="$PATH:$HOME/tools"
exec env -u WAYLAND_DISPLAY QT_QPA_PLATFORM=xcb xvfb-run -a -s "-screen 0 3840x2160x24" python3 "$(dirname "$0")/preview.py" "$@"
