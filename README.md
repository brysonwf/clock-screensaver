# Clock screensaver

An old clock face for the KDE Plasma lock screen. It is mostly black: only the hands, the current hour and the minutes stand out, in grainy old watch paint on dark stone.

![The clock and an example tide](screenshot.png)

- Sixty small segments around the dial glow softly, brightest near the minute hand.
- Hands and hour figures are 3D pictures: watch paint in thin metal frames, or tinted glass that glows from inside.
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
The strip below is one day from sunrise to sunset. Its lit part is prime time on the beach: from 2.5 hours before low tide until 1.5 hours after
(`before` and `after` in `Tides.qml`, in minutes), when the sand is wide and firm. It says nothing about waves or rip currents.
`./tides.sh off && ./install.sh` removes them.

## A screen that stays on

The whole picture wanders a little every minute, so nothing burns into the screen. To see the clock all night, switch off "Screen Energy Saving" in
System Settings, Power Management.

## Change it

Look and colors are at the top of `Clock.qml`. To see a change without installing it (needs `python3-pyqt5.qtquick` and `xvfb`):

    QT_QPA_PLATFORM=xcb xvfb-run -s "-screen 0 1920x1080x24" ./preview.py out.png

Two looks are ready in `looks/`: `lume` (grainy old watch paint on dark stone) and `uranium` (glowing glass). Choose with `look` at the top of `Clock.qml`.
Blender draws them: `render/glass.py` one look, `render/looks.py` several to compare (also steel, smoked, brass, granite, jade).

The desktop can use it too: right-click the desktop, Configure Desktop and Wallpaper, "Glow clock".

## License

GPL-2.0, see `LICENSE`.
