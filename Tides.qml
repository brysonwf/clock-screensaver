// The next high and low tide, how long until each, and where the water stands between them now.
import QtQuick 2.15
import "tides.js" as Table

Item {
    id: tides
    property date now
    property color lit
    property color dim
    property real unit: 100
    readonly property int minute: Math.floor(now.getTime() / 60000)
    readonly property int next: {
        for (var i = 0; i < Table.list.length; i++)
            if (Table.list[i][0] > minute * 60) return i
        return -1
    }
    visible: next > 0 && next + 1 < Table.list.length
    height: rows.height

    function at(i) { return visible ? Table.list[i] : [0, 0] }
    function left(when) {
        var minutes = Math.max(0, Math.round(when / 60) - minute)
        return "in " + (minutes >= 60 ? Math.floor(minutes / 60) + " h " : "") + minutes % 60 + " min"
    }

    Column {
        id: rows
        width: parent.width
        spacing: tides.unit * 0.09
        Repeater {
            model: 2
            Column {
                readonly property var tide: tides.at(tides.next + index)
                width: rows.width
                Text {
                    text: parent.tide[1] ? "HIGH TIDE" : "LOW TIDE"
                    color: tides.lit; opacity: index ? 0.35 : 0.6
                    font.family: "Hack"; font.pixelSize: tides.unit * 0.055; font.letterSpacing: tides.unit * 0.008
                }
                Text {
                    text: Qt.formatTime(new Date(parent.tide[0] * 1000), "h:mm AP")
                    color: tides.lit; opacity: index ? 0.4 : 0.9
                    font.family: "Liberation Serif"; font.bold: true; font.pixelSize: tides.unit * 0.15
                }
                Text {
                    text: tides.left(parent.tide[0])
                    color: tides.lit; opacity: index ? 0.35 : 0.6
                    font.family: "Hack"; font.pixelSize: tides.unit * 0.055
                }
            }
        }
        Canvas {
            id: wave
            width: rows.width
            height: tides.unit * 0.24
            readonly property int minute: tides.minute
            onMinuteChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                if (!tides.visible) return
                // From the last tide to the one after next; between two tides the water follows half a cosine.
                var a = tides.at(tides.next - 1), b = tides.at(tides.next), c = tides.at(tides.next + 1), pad = tides.unit * 0.03
                function spot(t) {
                    var p = t < b[0] ? a : b, q = t < b[0] ? b : c, share = (t - p[0]) / (q[0] - p[0])
                    var level = p[1] + (q[1] - p[1]) * (1 - Math.cos(Math.PI * share)) / 2
                    return [pad + (width - 2 * pad) * (t - a[0]) / (c[0] - a[0]), pad + (height - 2 * pad) * (1 - level)]
                }
                ctx.strokeStyle = tides.lit
                ctx.globalAlpha = 0.3
                ctx.lineWidth = tides.unit * 0.008
                ctx.beginPath()
                for (var i = 0; i <= 80; i++) { var s = spot(a[0] + (c[0] - a[0]) * i / 80); i ? ctx.lineTo(s[0], s[1]) : ctx.moveTo(s[0], s[1]) }
                ctx.stroke()
                var here = spot(tides.minute * 60)
                ctx.globalAlpha = 0.95
                ctx.fillStyle = tides.lit
                ctx.beginPath(); ctx.arc(here[0], here[1], tides.unit * 0.02, 0, 2 * Math.PI); ctx.fill()
            }
        }
    }
}
