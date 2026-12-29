# Clock screensaver

An old clock face for the KDE Plasma lock screen. It is mostly black: only the hands, the current hour and the minutes glow, like uranium glass.

![The clock at 8:14](screenshot.png)

- Sixty small segments around the dial glow softly, brightest near the minute hand.
- Hands and hour figures are 3D pictures: tinted glass that glows from inside, set in metal frames.
- Locking, the password field and unlocking stay KDE's own. This is a wallpaper for the lock screen, not a new lock.

## Install

Made for KDE Plasma 5.27 (tested on Ubuntu 24.04). Plasma 6 is not supported yet.

    git clone https://github.com/brysonwf/clock-screensaver.git
    cd clock-screensaver
    ./install.sh

Lock the screen (Meta+L) to see it. `./install.sh back` returns to the standard lock screen.

## Tides (optional, US)

    ./tides.sh STATION && ./install.sh

shows water left of the dial that rises and sinks with the tide, under the time of the next high or low tide. STATION is the number of a
[NOAA tide station](https://tidesandcurrents.noaa.gov/tide_predictions.html). The times up to the end of next year are fetched once; the clock itself never goes online.
`./tides.sh off && ./install.sh` removes them.

## Change it

Colors are at the top of `Clock.qml` (`lit` and `dim`). To see a change without installing it (needs `python3-pyqt5.qtquick` and `xvfb`):

    QT_QPA_PLATFORM=xcb xvfb-run -s "-screen 0 1920x1080x24" ./preview.py out.png

The glass pictures in `glass/` come from Blender: `render/glass.py` draws them, `render/looks.py` draws all four looks (steel, smoked, uranium, brass) to compare.
Copy the pictures of another look into `glass/` to use it.

The desktop can use it too: right-click the desktop, Configure Desktop and Wallpaper, "Glow clock".

## License

GPL-2.0, see `LICENSE`.
