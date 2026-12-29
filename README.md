# Clock screensaver

An old clock face for the KDE Plasma lock screen. It is mostly black: only the hands, the current hour and the current minutes glow.

![The clock at 7:14](screenshot.png)

- Sixty small segments around the dial light up with the minutes, like a digital display bent into a circle.
- A spark on the inner ring marks the seconds.
- Locking, the password field and unlocking stay KDE's own. This is a wallpaper for the lock screen, not a new lock.

## Install

Made for KDE Plasma 5.27 (tested on Ubuntu 24.04). Plasma 6 is not supported yet.

    git clone https://github.com/brysonwf/clock-screensaver.git
    cd clock-screensaver
    ./install.sh

Lock the screen (Meta+L) to see it. `./install.sh back` returns to the standard lock screen.

## Change it

Colors are at the top of `Clock.qml` (`lit` and `dim`). To see a change without installing it (needs `python3-pyqt5.qtquick` and `xvfb`):

    QT_QPA_PLATFORM=xcb xvfb-run -s "-screen 0 1920x1080x24" ./preview.py out.png

The desktop can use it too: right-click the desktop, Configure Desktop and Wallpaper, "Glow clock".

## License

GPL-2.0, see `LICENSE`.
