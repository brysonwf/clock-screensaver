#!/usr/bin/env bash
# What the moving clock costs on the real graphics chip: an own invisible KDE desktop, apart from the one in use, plays it for some seconds.
# cost.sh [SECONDS, default 20] [more options of preview.py]. Nothing is installed, locked or unlocked.
set -eu
here=$(cd "$(dirname "$0")" && pwd); secs=${1:-20}; shift || true
own=$(mktemp -d); trap 'rm -rf "$own"' EXIT; chmod 700 "$own"
export XDG_RUNTIME_DIR=$own XDG_CONFIG_HOME=$own/config XDG_CACHE_HOME=$own/cache QT_LOGGING_RULES="qt.scenegraph.general=true"
unset WAYLAND_DISPLAY DISPLAY
# The chip the real desktop uses: Mesa is the Intel one here (Ubuntu's file name).
mesa=/usr/share/glvnd/egl_vendor.d/50_mesa.json; [ -z "${NVIDIA:-}" ] && [ -f $mesa ] && export __EGL_VENDOR_LIBRARY_FILENAMES=$mesa
run="env PYTHONUNBUFFERED=1 QT_QPA_PLATFORM=wayland python3 $here/preview.py $own/end.png --run --seconds $secs $*"
timeout $((secs + 40)) dbus-run-session -- kwin_wayland --virtual --width 1920 --height 1080 --no-lockscreen --socket clock-cost \
  --exit-with-session "$run" > "$own/log" 2>&1 || true
grep -aE "GL_RENDERER|% of a core|\.qml|Error|NOT" "$own/log" || tail -5 "$own/log"
