// One picture of the tide: water that rises to high tide and sinks to low tide, under the time of the next turn.
import QtQuick 2.15
import "tides.js" as Table

Item {
    id: tides
    property date now
    property color lit
    property real unit: 100
    property string texture: ""     // a picture of what the water is made of; plain color without
    readonly property int minute: Math.floor(now.getTime() / 60000)
    readonly property int next: {
        for (var i = 0; i < Table.list.length; i++)
            if (Table.list[i][0] > minute * 60) return i
        return -1
    }
    readonly property var from: next > 0 ? Table.list[next - 1] : [0, 0]
    readonly property var to: next > 0 ? Table.list[next] : [1, 0]
    // Between two tides the water follows half a cosine: 0 = low, 1 = high.
    readonly property real level: {
        var share = (minute * 60 - from[0]) / (to[0] - from[0])
        return from[1] + (to[1] - from[1]) * (1 - Math.cos(Math.PI * share)) / 2
    }
    readonly property string wait: {
        var minutes = Math.max(0, Math.round(to[0] / 60) - minute)
        return "in " + (minutes >= 60 ? Math.floor(minutes / 60) + " h " : "") + minutes % 60 + " min"
    }
    // Prime time on the beach: from before until after low tide, while it is light. [start, end, sunrise, sunset] in minutes.
    property int before: 150
    property int after: 90
    readonly property var beach: {
        for (var i = 0; i < Table.list.length; i++) {
            if (Table.list[i][1] || Table.list[i][0] / 60 + after <= minute) continue
            for (var k = 0; k < Table.sun.length; k++) {
                var rise = Math.round(Table.sun[k][0] / 60), set = Math.round(Table.sun[k][1] / 60)
                var start = Math.max(rise, Table.list[i][0] / 60 - before), end = Math.min(set, Table.list[i][0] / 60 + after)
                if (end - start >= 60 && end > minute) return [start, end, rise, set]
            }
        }
        return null
    }
    function clock(minutes) { return Qt.formatTime(new Date(Math.round(minutes / 5) * 300000), "h:mm AP") }
    visible: next > 0
    height: words.height + unit * 0.06 + basin.height + (beach ? strip.height + unit * 0.09 : 0)

    Column {
        id: words
        width: parent.width
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: tides.to[1] ? "HIGH TIDE" : "LOW TIDE"
            color: tides.lit; opacity: 0.6
            font.family: "Hack"; font.pixelSize: tides.unit * 0.055; font.letterSpacing: tides.unit * 0.008
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(new Date(tides.to[0] * 1000), "h:mm AP")
            color: tides.lit; opacity: 0.9
            font.family: "Liberation Serif"; font.bold: true; font.pixelSize: tides.unit * 0.15
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: tides.wait
            color: tides.lit; opacity: 0.6
            font.family: "Hack"; font.pixelSize: tides.unit * 0.055
        }
    }

    Canvas {
        id: basin
        anchors.top: words.bottom
        anchors.topMargin: tides.unit * 0.06
        width: parent.width
        height: tides.unit * 0.85
        readonly property real level: tides.level
        readonly property string stuff: tides.texture === "" ? "" : Qt.resolvedUrl(tides.texture)
        Component.onCompleted: if (stuff !== "") loadImage(stuff)
        onImageLoaded: requestPaint()
        onLevelChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        // A line of waves at height y; the water is what lies under it.
        function waves(ctx, y, size, shift) {
            ctx.beginPath()
            for (var x = 0; x <= width; x += 2) {
                var a = x / width * 2 * Math.PI
                ctx.lineTo(x, y + size * (Math.sin(a * 2 + shift) + 0.45 * Math.sin(a * 5 + shift * 2)))
            }
        }
        function water(ctx, y, size, shift, strength) {
            waves(ctx, y, size, shift)
            ctx.lineTo(width, height); ctx.lineTo(0, height); ctx.closePath()
            var deep = ctx.createLinearGradient(0, y, 0, height)
            deep.addColorStop(0, Qt.rgba(tides.lit.r * 0.42, tides.lit.g * 0.42, tides.lit.b * 0.42, strength))
            deep.addColorStop(1, Qt.rgba(tides.lit.r * 0.05, tides.lit.g * 0.07, tides.lit.b * 0.05, strength))
            if (stuff !== "" && isImageLoaded(stuff)) {
                ctx.save()
                ctx.clip()
                ctx.globalAlpha = strength
                ctx.drawImage(stuff, 0, height - width / 1.2, width, width / 1.2)
                ctx.globalAlpha = 1
                deep = ctx.createLinearGradient(0, y, 0, height)     // light from above, dark at the bottom
                deep.addColorStop(0, "rgba(0,0,0,0.10)")
                deep.addColorStop(0.05, "rgba(0,0,0,0.38)")
                deep.addColorStop(1, "rgba(0,0,0,0.90)")
                ctx.fillStyle = deep
                ctx.fillRect(0, 0, width, height)
                ctx.restore()
                return
            }
            ctx.fillStyle = deep
            ctx.fill()
        }

        onPaint: {
            var ctx = getContext("2d"), size = tides.unit * 0.013
            ctx.reset()
            // Low tide still has some water, high tide stays under the marks at the top.
            var top = height * 0.07, bottom = height * 0.86
            var y = bottom - (bottom - top) * level
            water(ctx, y - size * 1.2, size * 1.2, 2.1, 0.45)
            water(ctx, y, size, 0.4, 1)
            waves(ctx, y, size, 0.4)
            ctx.strokeStyle = tides.lit
            ctx.globalAlpha = 0.75
            ctx.lineWidth = tides.unit * 0.006
            ctx.stroke()
            // Small marks at the sides: how high it gets and how low.
            ctx.globalAlpha = 0.35
            ctx.fillStyle = tides.lit
            var marks = [top, bottom]
            for (var i = 0; i < 2; i++) {
                ctx.fillRect(0, marks[i], tides.unit * 0.05, tides.unit * 0.006)
                ctx.fillRect(width - tides.unit * 0.05, marks[i], tides.unit * 0.05, tides.unit * 0.006)
            }
        }
    }

    // The strip is one day from sunrise to sunset; the lit part is prime time, the small mark is now.
    Item {
        id: strip
        visible: tides.beach !== null
        anchors.bottom: parent.bottom
        width: parent.width
        height: tides.unit * 0.15
        readonly property var day: tides.beach || [0, 1, 0, 1]
        readonly property bool open: tides.minute >= day[0]
        function at(minutes) { return (minutes - day[2]) / (day[3] - day[2]) * width }
        Rectangle { width: parent.width; height: tides.unit * 0.04; radius: height / 2; color: tides.lit; opacity: 0.14 }
        Rectangle {
            x: strip.at(strip.day[0]); width: strip.at(strip.day[1]) - x
            height: tides.unit * 0.04; radius: height / 2
            color: tides.lit; opacity: strip.open ? 0.95 : 0.6
        }
        Rectangle {
            visible: tides.minute >= strip.day[2] && tides.minute <= strip.day[3]
            x: strip.at(tides.minute) - width / 2; y: -tides.unit * 0.015
            width: tides.unit * 0.012; height: tides.unit * 0.07; color: tides.lit
        }
        Text {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property bool today: new Date(strip.day[0] * 60000).getDate() === tides.now.getDate()
            text: "BEACH " + (strip.open ? "NOW, UNTIL " : (today ? "" : Qt.formatDate(new Date(strip.day[0] * 60000), "ddd").toUpperCase() + " ")
                  + tides.clock(strip.day[0]).slice(0, -3) + " - ") + tides.clock(strip.day[1])
            color: tides.lit; opacity: 0.6
            font.family: "Hack"; font.pixelSize: tides.unit * 0.055
        }
    }
}
