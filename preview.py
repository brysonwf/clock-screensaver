#!/usr/bin/env python3
"""The clock from this folder in a window of its own; nothing is installed or changed. Called by preview.sh.
preview.py OUT.png|OUT.mp4 [--at "2026-12-28 20:33"] [--seconds 15] [--from S] [--size 1920x1080] [--style round] [--travel 20] [--tides FILE] [--still] [--run]
Without --tides it shows made-up ones. --loop: 48 seconds at the true speed;
at the join the landscape fades over within a second. --from: where in the movement to start (a crab: 45 to 70, 264 to 289).
--run: play in real time for --seconds and tell the processor time."""
import argparse
import math
import os
import shutil
import subprocess
import sys
import tempfile
import time

from PyQt5.QtCore import QDateTime, QEventLoop, QTime, QTimer, QUrl
from PyQt5.QtQuick import QQuickView
from PyQt5.QtWidgets import QApplication

HERE = os.path.dirname(os.path.abspath(__file__))
FRAMES = 30


def options():
    ask = argparse.ArgumentParser()
    ask.add_argument("out")
    ask.add_argument("--at", default="")
    ask.add_argument("--seconds", type=float, default=15)
    ask.add_argument("--from", dest="start", type=float, default=100)
    ask.add_argument("--loop", action="store_true")
    ask.add_argument("--travel", type=int, default=20)
    ask.add_argument("--size", default="1920x1080")
    ask.add_argument("--style", default="shore")
    ask.add_argument("--tides", default="")
    ask.add_argument("--still", action="store_true")
    ask.add_argument("--run", action="store_true")
    ask = ask.parse_args()
    if ask.loop:
        ask.seconds, ask.start = 49, 96
    return ask


def made_up(day):
    """Tides of no real place for the days around one: a turn every 6 hours and 12 minutes, daylight from 7:15 to 17:05."""
    first = round((day.toSecsSinceEpoch() - 1798300800) / 44640) * 2 - 8
    tides = [[1798300800 + n * 22320, n % 2, [0.1, 4.6, 0.6, 5.0][n % 4]] for n in range(first, first + 24)]
    for n, tide in enumerate(tides):                        # now strong, now weak
        tide[2] = round(2.6 + (tide[2] - 2.6) * (0.80 + 0.20 * math.cos((first + n - 3) / 5)), 2)
    sun = [[QDateTime(day.date().addDays(n), QTime(*t)).toSecsSinceEpoch() for t in ((7, 15), (17, 5))] for n in range(-3, 6)]
    return f".pragma library\nvar list = {tides};\nvar sun = {sun};\n"


def folder(tides, day):
    """A copy with other tides, so that the files here stay as they are."""
    copy = tempfile.TemporaryDirectory()
    for name in os.listdir(HERE):
        if name.endswith((".qml", ".js")):
            shutil.copy(os.path.join(HERE, name), copy.name)
    os.symlink(os.path.join(HERE, "looks"), os.path.join(copy.name, "looks"))
    if tides:
        shutil.copy(tides, os.path.join(copy.name, "tides.js"))
    else:
        with open(os.path.join(copy.name, "tides.js"), "w", encoding="utf-8") as file:
            file.write(made_up(day))
    return copy.name, copy


def wait(milliseconds):
    loop = QEventLoop()
    QTimer.singleShot(milliseconds, loop.quit)
    loop.exec_()


def film(view, face, ask):
    size = f"{view.width()}x{view.height()}"
    # The movement on the wave repeats after 48 seconds, only the landscape has moved on: the 49th second fades over into the first.
    fade = ["-filter_complex",
            "[0]split=3[a][b][c];[a]trim=1:48,setpts=PTS-STARTPTS[mid];[b]trim=48:49,setpts=PTS-STARTPTS[end];[c]trim=0:1,setpts=PTS-STARTPTS[start];"
            f"[end][start]blend=all_expr='A*(1-(N+1)/{FRAMES + 1})+B*(N+1)/{FRAMES + 1}'[join];[mid][join]concat"] if ask.loop else []
    tool = subprocess.Popen(["ffmpeg", "-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "bgra", "-s", size, "-r", str(FRAMES), "-i", "-", *fade,
                             "-pix_fmt", "yuv420p", "-c:v", "libx264", "-crf", "17", "-movflags", "+faststart", ask.out], stdin=subprocess.PIPE)
    for n in range(round(ask.seconds * FRAMES)):
        face.setProperty("seconds", ask.start + n / FRAMES)
        picture = view.grabWindow().convertToFormat(4)
        tool.stdin.write(picture.constBits().asstring(picture.byteCount()))
    tool.stdin.close()
    return tool.wait() == 0


def main():
    ask = options()
    app = QApplication(sys.argv[:1])
    when = QDateTime.fromString(ask.at, "yyyy-MM-dd H:mm") if ask.at else QDateTime.currentDateTime()
    place, copy = folder(ask.tides, when)
    view = QQuickView()
    view.setResizeMode(QQuickView.SizeRootObjectToView)
    view.setInitialProperties({"now": when, "style": ask.style, "moving": not ask.still, "live": ask.run, "travel": ask.travel})
    view.setSource(QUrl.fromLocalFile(os.path.join(place, "Clock.qml")))
    face = view.rootObject()
    view.resize(*map(int, ask.size.split("x")))
    face.setProperty("now", when)
    face.setProperty("seconds", ask.start)
    view.show()
    wait(1200)
    if ask.run:
        before, begin = time.process_time(), time.time()
        wait(round(ask.seconds * 1000))
        print(f"{(time.process_time() - before) / (time.time() - begin) * 100:.1f}% of a core", file=sys.stderr)
    good = film(view, face, ask) if ask.out.endswith(".mp4") else view.grabWindow().save(ask.out)
    print("saved" if good else "NOT saved", ask.out)
    view.close()
    del view, copy
    app.quit()


main()
