// An old clock face that glows only where the time is. Hands and hour figures are pictures of uranium glass in metal frames
// (made by render/glass.py). Everything else is barely there, so the screen stays mostly black.
import QtQuick 2.15

Rectangle {
    id: face
    color: "black"
    property date now: new Date()
    property color lit: "#96ff46"
    property color dim: "#20251f"
    readonly property real dial: Math.min(width, height) * 0.42
    readonly property int hours: now.getHours() % 12
    readonly property int minutes: now.getMinutes()

    Timer { interval: 1000; running: true; repeat: true; onTriggered: face.now = new Date() }

    // One unit in the pictures is the dial's radius, 1000 pixels long.
    component Glass: Image {
        width: sourceSize.width * face.dial / 1000
        height: sourceSize.height * face.dial / 1000
        smooth: true
        mipmap: true
        antialiasing: true
    }
    component Hand: Glass {
        property real turn: 0
        readonly property real pivot: height / 1.3
        x: (face.width - width) / 2
        y: face.height / 2 - pivot
        transform: Rotation { origin.x: width / 2; origin.y: pivot; angle: turn }
    }

    // The glow is costly to draw, so the dial is painted once a minute only; the hands are turned, not painted.
    Canvas {
        id: ring
        anchors.fill: parent
        readonly property int minuteOfDay: face.now.getHours() * 60 + face.minutes
        onMinuteOfDayChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d"), r = face.dial, m = face.minutes
            ctx.reset()
            ctx.translate(width / 2, height / 2)
            ctx.textAlign = "center"
            ctx.textBaseline = "middle"
            // The whole ring glows a little; the segments near the minute hand are the bright ones.
            for (var i = 0; i < 60; i++) {
                var away = Math.min((i - m + 60) % 60, (m - i + 60) % 60)
                ctx.save()
                ctx.rotate(i * Math.PI / 30)
                ctx.globalAlpha = 0.24 + 0.76 * Math.exp(-Math.pow(away / 2.6, 2))
                ctx.fillStyle = face.lit
                ctx.shadowColor = face.lit
                ctx.shadowBlur = r * 0.05
                ctx.fillRect(-r * 0.010, -r, r * 0.020, r * (i % 5 === 0 ? 0.055 : 0.032))
                ctx.restore()
            }
            for (var k = 0; k < 12; k++) {
                var x = Math.sin(k * Math.PI / 6) * r, y = -Math.cos(k * Math.PI / 6) * r
                var on = k === Math.floor(m / 5)
                ctx.fillStyle = on ? face.lit : face.dim
                ctx.shadowColor = on ? face.lit : "transparent"
                ctx.shadowBlur = on ? r * 0.04 : 0
                ctx.font = Math.round(r * 0.07) + "px 'Hack'"
                ctx.fillText(k === 0 ? "60" : String(k * 5), x * 0.885, y * 0.885)
                if (k === face.hours) continue
                ctx.fillStyle = face.dim
                ctx.shadowColor = "transparent"
                ctx.shadowBlur = 0
                ctx.font = "bold " + Math.round(r * 0.21) + "px 'Liberation Serif'"
                ctx.fillText(k === 0 ? "12" : String(k), x * 0.695, y * 0.695)
            }
        }
    }

    Glass {
        readonly property real way: face.hours * Math.PI / 6
        source: "glass/" + (face.hours === 0 ? 12 : face.hours) + ".png"
        x: face.width / 2 + Math.sin(way) * face.dial * 0.695 - width / 2
        y: face.height / 2 - Math.cos(way) * face.dial * 0.695 - height / 2
    }
    Hand { source: "glass/hour.png"; turn: face.hours * 30 + face.minutes / 2 }
    Hand { source: "glass/minute.png"; turn: face.minutes * 6 }
    Hand { source: "glass/second.png"; turn: face.now.getSeconds() * 6 }
    Glass { source: "glass/hub.png"; anchors.centerIn: parent }

    // Tides stand in the empty space left of the dial, when there is room and tides.sh has been run.
    Tides {
        readonly property real room: (face.width - 2 * face.dial) / 2
        now: face.now; lit: face.lit; dim: face.dim; unit: face.dial
        width: face.dial * 0.62
        x: (room - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        opacity: room > width * 1.15 ? 1 : 0
    }
}
