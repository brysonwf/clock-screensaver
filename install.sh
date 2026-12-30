#!/usr/bin/env bash
# Puts the glowing clock on KDE's lock screen. The lock itself, the password field and the unlocking stay KDE's own. Back: install.sh back
set -eu
here=$(cd "$(dirname "$0")" && pwd); to=~/.local/share/plasma/wallpapers/glowclock
rc=(kwriteconfig5 --file kscreenlockerrc)
if [ "${1:-}" = back ]; then
  "${rc[@]}" --group Greeter --key WallpaperPlugin --delete
  "${rc[@]}" --group Greeter --group LnF --group General --key alwaysShowClock --delete
  rm -rf "$to"; echo "standard lock screen again"; exit 0
fi
rm -rf "$to"; mkdir -p "$to"; cp -r "$here/plugin/." "$to/"; cp -r "$here/"*.qml "$here/"*.js "$here/looks" "$to/contents/ui/"
if [ -f ~/.config/clock-screensaver/tides.js ]; then cp ~/.config/clock-screensaver/tides.js "$to/contents/ui/"; fi
if [ -f ~/.config/clock-screensaver/travel ];
then sed -i "s/^var travel = .*/var travel = $(tr -dc 0-9 < ~/.config/clock-screensaver/travel);/" "$to/contents/ui/settings.js"; fi
"${rc[@]}" --group Greeter --key WallpaperPlugin glowclock
"${rc[@]}" --group Greeter --group LnF --group General --key alwaysShowClock --type bool false   # KDE's own clock would lie on top of ours
echo installed
