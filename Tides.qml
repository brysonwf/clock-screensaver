// One picture of the tide for beside the round face: water that rises and sinks, over a small line about the next turn.
import QtQuick 2.15

Item {
    id: tides
    property var table
    property color lit
    property real unit: 100
    property string letterFont: "Hack"
    property real letters: 18       // height of the small line
    property string texture: ""     // a picture of what the water is made of; plain color without
    visible: table.known
    height: basin.height + letters * 1.8

    Canvas {
        id: basin
        width: parent.width
        height: tides.unit * 0.85
        readonly property real level: tides.table.level
        readonly property string stuff: tides.texture === "" ? "" : Qt.resolvedUrl(tides.texture)
        Component.onCompleted: if (stuff !== "") loadImage(stuff)
        onStuffChanged: if (stuff !== "") loadImage(stuff)
        onImageLoaded: requestPaint()
        onLevelChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        // A line of waves at height y; the water is what lies under it.
        function waves(ctx, y, size, shift) {
            ctx.beginPath()
            for (var x = 0; x < width + 2; x += 2) {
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
                var wide = Math.max(width, height * 1.2)     // fills the basin to all sides
                ctx.drawImage(stuff, (width - wide) / 2, height - wide / 1.2, wide, wide / 1.2)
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

    Text {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        text: tides.table.turn
        color: tides.lit; opacity: 0.6
        font.family: tides.letterFont; font.pixelSize: tides.letters
    }
}
