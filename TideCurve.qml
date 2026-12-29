// The tide of about a day as one curve: the waterline of a beach seen from above. A dot marks now, the good time for the beach has its hours.
import QtQuick 2.15
import "tide-rules.js" as Rules

Canvas {
    id: curve
    property var table
    property color lit
    property color sand
    property string letters
    property real unit: 100
    property int back: 4 * 60       // minutes to the left and to the right of now
    property int ahead: 22 * 60
    readonly property int minute: table.minute
    readonly property int first: minute - back
    readonly property real small: Math.max(12, unit * 0.056)
    // Whether the next good time stands on the curve with both its ends; otherwise it has to be written elsewhere.
    readonly property bool told: table.beach !== null && fits(table.beach)
    property real margin: unit * 0.4                // free below the lowest water
    property var levelAt
    property bool plain: true       // draws sand and water itself, as plain colors
    onPlainChanged: requestPaint()
    visible: table.known

    onMinuteChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onLitChanged: requestPaint()

    FontMetrics { id: measure; font.family: curve.letters; font.pixelSize: curve.small }

    function px(minutes) { return (minutes - first) / (back + ahead) * width }
    function heightAt(level, x) {
        var share = (level || Rules.levels(table.place, first))(first + x / width * (back + ahead)), top = unit * 0.10, bottom = height - margin
        return share < 0 ? -1 : bottom - (bottom - top) * share
    }
    function py(x) { return heightAt(levelAt, x) }
    // The start is written left of its shoreline, the end right of it: both on the water, and the two never meet.
    function labels(beach) {
        var a = Rules.clock(table.place, beach[0]), b = Rules.clock(table.place, beach[1]), gap = small * 0.9
        return [[a, px(beach[0]) - gap - measure.advanceWidth(a)], [b, px(beach[1]) + gap]]
    }
    function fits(beach) {
        var both = labels(beach)
        return both[0][1] >= 0 && both[1][1] + measure.advanceWidth(both[1][0]) <= width
    }

    function trace(ctx, from, to) {
        ctx.beginPath()
        for (var x = from; ; x = Math.min(to, x + 3)) {
            var y = py(x)
            if (y >= 0) ctx.lineTo(x, y)
            if (x >= to) break
        }
    }
    // A thin line in a soft light.
    function glow(ctx, from, to, color, wide, strength) {
        from = Math.max(0, from); to = Math.min(width, to)
        if (to <= from) return
        ctx.strokeStyle = color
        ;[[4, 0.08], [2.2, 0.16], [1, 1]].forEach(function(layer) {
            trace(ctx, from, to)
            ctx.lineWidth = wide * layer[0]
            ctx.globalAlpha = strength * layer[1]
            ctx.stroke()
        })
    }
    // Plain water and sand without pictures, for where the living beach cannot run.
    function fill(ctx, beaches) {
        function area(from, to, down, color) {
            var reach = unit * 0.45 * down, soft = ctx.createLinearGradient(0, py((from + to) / 2), 0, py((from + to) / 2) + reach)
            soft.addColorStop(0, color); soft.addColorStop(1, "black")
            trace(ctx, from, to)
            ctx.lineTo(to, down > 0 ? height : 0); ctx.lineTo(from, down > 0 ? height : 0)
            ctx.fillStyle = soft; ctx.fill()
        }
        area(0, width, 1, "#0a2a5a")
        beaches.forEach(function(beach) { area(Math.max(0, px(beach[0])), Math.min(width, px(beach[1])), -1, "#6b4a26") })
    }
    function darken(ctx) {
        ctx.globalAlpha = 1
        ctx.globalCompositeOperation = "destination-out"
        // Into the dark at the sides and at the lower edge.
        ;[0, width].forEach(function(side) {
            var inner = side ? width - unit * 0.3 : unit * 0.3, dark = ctx.createLinearGradient(side, 0, inner, 0)
            dark.addColorStop(0, "rgba(0,0,0,1)")
            dark.addColorStop(1, "rgba(0,0,0,0)")
            ctx.fillStyle = dark
            ctx.fillRect(Math.min(side, inner), 0, unit * 0.3 + 2, height)
        })
        var fade = ctx.createLinearGradient(0, height - unit * 0.2, 0, height)
        fade.addColorStop(0, "rgba(0,0,0,0)")
        fade.addColorStop(1, "rgba(0,0,0,1)")
        ctx.fillStyle = fade
        ctx.fillRect(0, height - unit * 0.2, width + 2, unit * 0.2 + 2)
        ctx.globalCompositeOperation = "source-over"
    }

    onPaint: {
        var ctx = getContext("2d"), here = px(minute), wide = unit * 0.008, taken = [], place = table.place
        ctx.reset()
        if (!table.known) return
        levelAt = Rules.levels(place, first)
        ctx.lineJoin = "round"
        var beaches = Rules.beaches(place, first, minute + ahead)
        if (plain) fill(ctx, beaches)
        glow(ctx, 0, here, lit, wide, 0.25)
        glow(ctx, here, width, lit, wide, 0.5)
        beaches.forEach(function(beach) {
            glow(ctx, px(beach[0]), Math.min(px(beach[1]), here), sand, wide, 0.3)
            glow(ctx, Math.max(px(beach[0]), here), px(beach[1]), sand, wide, 0.7)
        })

        darken(ctx)

        // Writes a word above (-1) or below (1) the curve, clear of it over its whole width; not at all if something is there already.
        function write(text, left, side, size, color, strength, gap) {
            ctx.font = Math.round(size) + "px '" + letters + "'"
            var w = ctx.measureText(text).width, y = side < 0 ? 1e9 : -1e9
            if (left < 0 || left + w > width) return
            for (var x = left; x <= left + w; x += 2) y = side < 0 ? Math.min(y, py(x)) : Math.max(y, py(x))
            y += side * gap
            var box = [left - size / 3, side < 0 ? y - size : y, left + w + size / 3, side < 0 ? y : y + size]
            for (var i = 0; i < taken.length; i++)
                if (box[0] < taken[i][2] && box[2] > taken[i][0] && box[1] < taken[i][3] && box[3] > taken[i][1]) return
            taken.push(box)
            ctx.globalAlpha = strength
            ctx.fillStyle = color
            ctx.fillText(text, left, side < 0 ? y : y + size * 0.8)
        }

        beaches.forEach(function(beach) {
            if (!fits(beach)) return
            labels(beach).forEach(function(l) { write(l[0], l[1], 1, small, Qt.lighter(sand, 1.2), beach[1] > minute ? 1 : 0.5, unit * 0.06) })
        })
        Rules.turns(place, first, minute + ahead).forEach(function(turn) {
            var word = turn[1] ? "high" : "low"
            if (beaches.some(function(b) { return turn[0] > b[0] - 45 && turn[0] < b[1] + 45 })) return
            write(word, px(turn[0]) - measure.advanceWidth(word) / 2, 1, small * 0.9, lit, 0.8, unit * 0.06)
        })

        // Now: a pale dot in a dark ring, clear of both sand and water.
        ;[[0.060, lit, 0.16], [0.034, "#000814", 0.85], [0.021, "#e6f3ff", 1]].forEach(function(dot) {
            ctx.beginPath()
            ctx.arc(here, py(here), unit * dot[0], 0, 2 * Math.PI)
            ctx.fillStyle = dot[1]
            ctx.globalAlpha = dot[2]
            ctx.fill()
        })
    }
}
