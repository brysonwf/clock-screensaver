// An old clock face that glows only where the time is. Hands and hour figures are pictures of uranium glass in metal frames
// (made by render/glass.py). Everything else is barely there, so the screen stays mostly black.
import QtQuick 2.15

Rectangle {
    id: face
    color: "black"
    property date now: new Date()
    // The folder in looks/ with the pictures. Stone looks bring a dial and hardly glow.
    property string look: "lume"
    readonly property bool stone: look !== "uranium"
    property color lit: stone ? "#a3cc5c" : "#96ff46"
    property color dim: stone ? "#2b3128" : "#20251f"
    readonly property real dial: Math.min(width, height) * 0.42
    // With tides on the left the clock stands on the right; alone it is in the middle. A narrow screen has room for the clock only.
    readonly property bool wide: tides.visible && width > 3.6 * dial
    readonly property real middle: wide ? width - dial * 1.18 : width / 2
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
        x: face.middle - width / 2
        y: face.height / 2 - pivot
        transform: Rotation { origin.x: width / 2; origin.y: pivot; angle: turn }
    }

    // Nothing stays in one place for long, so nothing burns into the screen: a few pixels a minute, never the same round twice in a night.
    Item {
        id: stage
        readonly property real minute: Math.floor(face.now.getTime() / 60000)
        width: face.width; height: face.height
        x: Math.round(face.dial * 0.15 * Math.sin(minute * 2 * Math.PI / 97))
        y: Math.round((face.height / 2 - face.dial * 1.03) * Math.sin(minute * 2 * Math.PI / 61))

        Glass { visible: face.stone; source: face.stone ? "looks/" + face.look + "/dial.png" : ""; x: face.middle - width / 2; y: (face.height - height) / 2 }

        // The glow is costly to draw, so the dial is painted once a minute only; the hands are turned, not painted.
        Canvas {
            id: ring
            anchors.fill: parent
            readonly property int minuteOfDay: face.now.getHours() * 60 + face.minutes
            onMinuteOfDayChanged: requestPaint()
            readonly property real middle: face.middle
            onMiddleChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d"), r = face.dial, m = face.minutes
                ctx.reset()
                ctx.translate(face.middle, height / 2)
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
                    ctx.shadowBlur = r * (face.stone ? 0.012 : 0.05)
                    ctx.fillRect(-r * 0.010, -r, r * 0.020, r * (i % 5 === 0 ? 0.055 : 0.032))
                    ctx.restore()
                }
                for (var k = 0; k < 12; k++) {
                    var x = Math.sin(k * Math.PI / 6) * r, y = -Math.cos(k * Math.PI / 6) * r
                    var on = k === Math.floor(m / 5)
                    ctx.fillStyle = on ? face.lit : face.dim
                    ctx.shadowColor = on ? face.lit : "transparent"
                    ctx.shadowBlur = on ? r * (face.stone ? 0.012 : 0.04) : 0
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
            source: "looks/" + face.look + "/" + (face.hours === 0 ? 12 : face.hours) + ".png"
            x: face.middle + Math.sin(way) * face.dial * 0.695 - width / 2
            y: face.height / 2 - Math.cos(way) * face.dial * 0.695 - height / 2
        }
        Hand { source: "looks/" + face.look + "/hour.png"; turn: face.hours * 30 + face.minutes / 2 }
        Hand { source: "looks/" + face.look + "/minute.png"; turn: face.minutes * 6 }
        Hand { source: "looks/" + face.look + "/second.png"; turn: face.now.getSeconds() * 6 }
        Glass { source: "looks/" + face.look + "/hub.png"; x: face.middle - width / 2; y: (face.height - height) / 2 }

        Tides {
            id: tides
            now: face.now; lit: face.lit; texture: face.stone ? "looks/" + face.look + "/water.png" : ""; unit: face.dial * 1.25
            width: face.dial * 1.0
            x: (face.middle - face.dial - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            opacity: face.wide ? 1 : 0
        }
    }
}
