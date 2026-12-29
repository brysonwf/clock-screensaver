// An old clock face that glows only where the time is: the hands, the current hour and the current five minutes.
// Everything else is barely there, so the screen stays mostly black.
import QtQuick 2.15

Canvas {
    id: face
    property date now: new Date()
    property color lit: "#ffb454"
    property color dim: "#2b2722"

    // The glow is costly to draw, so the dial is painted once a minute only; the seconds spark below is a separate small item.
    readonly property int minuteOfDay: now.getHours() * 60 + now.getMinutes()
    onMinuteOfDayChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    Timer { interval: 1000; running: true; repeat: true; onTriggered: face.now = new Date() }

    function glow(ctx, on, size) {
        ctx.shadowColor = on ? lit : "transparent"
        ctx.shadowBlur = on ? size : 0
        ctx.fillStyle = on ? lit : dim
        ctx.strokeStyle = on ? lit : dim
    }

    // A pocket watch hand: slim stem, open ring near the tip, pointed end.
    function hand(ctx, angle, length, width, ring) {
        ctx.save()
        ctx.rotate(angle)
        ctx.lineWidth = width
        ctx.lineCap = "round"
        ctx.beginPath()
        ctx.moveTo(0, length * 0.16)
        ctx.lineTo(0, -length * 0.70 + ring)
        ctx.stroke()
        ctx.beginPath()
        ctx.arc(0, -length * 0.70, ring, 0, 2 * Math.PI)
        ctx.stroke()
        ctx.beginPath()
        ctx.moveTo(-width * 1.1, -length * 0.70 - ring)
        ctx.lineTo(0, -length)
        ctx.lineTo(width * 1.1, -length * 0.70 - ring)
        ctx.closePath()
        ctx.fill()
        ctx.restore()
    }

    onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        ctx.fillStyle = "black"
        ctx.fillRect(0, 0, width, height)
        var r = Math.min(width, height) * 0.42
        var h = now.getHours() % 12, m = now.getMinutes()
        ctx.translate(width / 2, height / 2)
        ctx.textAlign = "center"
        ctx.textBaseline = "middle"

        // Sixty small segments, lit up to the minute, like a digital display bent round the dial.
        for (var i = 0; i < 60; i++) {
            ctx.save()
            ctx.rotate(i * Math.PI / 30)
            glow(ctx, i <= m, r * 0.02)
            ctx.globalAlpha = i <= m ? (i === m ? 1 : 0.55) : 1
            var big = i % 5 === 0
            ctx.fillRect(-r * 0.011, -r, r * 0.022, r * (big ? 0.055 : 0.032))
            ctx.restore()
        }
        // Minutes in small upright figures: the last full five glows.
        for (var k = 0; k < 12; k++) {
            var a = k * Math.PI / 6
            glow(ctx, k === Math.floor(m / 5), r * 0.05)
            ctx.font = Math.round(r * 0.07) + "px 'Hack'"
            ctx.fillText(k === 0 ? "60" : String(k * 5), Math.sin(a) * r * 0.885, -Math.cos(a) * r * 0.885)
        }
        // Hours in large old book figures, all upright.
        for (var n = 0; n < 12; n++) {
            var b = n * Math.PI / 6
            glow(ctx, n === h, r * 0.10)
            ctx.font = "bold " + Math.round(r * 0.21) + "px 'Liberation Serif'"
            ctx.fillText(n === 0 ? "12" : String(n), Math.sin(b) * r * 0.695, -Math.cos(b) * r * 0.695)
        }
        glow(ctx, false, 0)
        ctx.lineWidth = r * 0.004
        ctx.beginPath(); ctx.arc(0, 0, r * 0.82, 0, 2 * Math.PI); ctx.stroke()
        ctx.beginPath(); ctx.arc(0, 0, r * 0.57, 0, 2 * Math.PI); ctx.stroke()

        glow(ctx, true, r * 0.07)
        hand(ctx, (h + m / 60) * Math.PI / 6, r * 0.52, r * 0.022, r * 0.045)
        hand(ctx, m * Math.PI / 30, r * 0.80, r * 0.015, r * 0.032)
        ctx.beginPath(); ctx.arc(0, 0, r * 0.032, 0, 2 * Math.PI); ctx.fill()
    }

    Rectangle {
        readonly property real dial: Math.min(face.width, face.height) * 0.42
        readonly property real turn: face.now.getSeconds() * Math.PI / 30
        width: dial * 0.024; height: width; radius: width / 2
        color: face.lit
        x: face.width / 2 + Math.sin(turn) * dial * 0.57 - width / 2
        y: face.height / 2 - Math.cos(turn) * dial * 0.57 - height / 2
    }
}
