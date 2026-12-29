#!/usr/bin/env python3
"""Picture of Clock.qml without installing it: xvfb-run -s "-screen 0 1920x1080x24" preview.py out.png [H M S [WIDTH HEIGHT [round]]]"""
import os
import sys

os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PyQt5.QtCore import QDateTime, QTimer, QUrl
from PyQt5.QtQuick import QQuickView
from PyQt5.QtWidgets import QApplication

app = QApplication(sys.argv)
view = QQuickView()
view.setResizeMode(QQuickView.SizeRootObjectToView)
view.setSource(QUrl.fromLocalFile(os.path.join(os.path.dirname(os.path.abspath(__file__)), "Clock.qml")))
view.resize(1920, 1080)
if len(sys.argv) > 4:
    hour, minute, second = map(int, sys.argv[2:5])
    view.rootObject().setProperty("live", False)
    view.rootObject().setProperty("now", QDateTime(2026, 12, 28, hour, minute, second))
if len(sys.argv) > 6:
    view.resize(int(sys.argv[5]), int(sys.argv[6]))
if len(sys.argv) > 7:
    view.rootObject().setProperty("style", sys.argv[7])
view.show()


def shoot():
    picture = view.grabWindow()
    print("saved" if picture.save(sys.argv[1]) else f"NOT saved, picture is {picture.size()}")
    app.quit()


QTimer.singleShot(700, shoot)
app.exec_()
