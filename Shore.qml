// The beach clock: one picture of the beach from above whose waterline is the tide of the next hours.
import QtQuick 2.15
import "coast-life.js" as Life
import "shore-scene.js" as Scene

Item {
    id: shore
    property var place
    property date now
    property int travel: 0          // minutes to the beach
    property real seconds: 0
    property bool moving: true
    property string letters
    readonly property bool lives: coast.item !== null && coast.item.works
    readonly property int minute: Math.floor(now.getTime() / 60000)
    readonly property real exact: Math.floor(now.getTime() / 10000) / 6      // the line moves on every ten seconds, by less than a pixel or two
    readonly property var plan: Scene.plan(place, minute, travel)
    property var scene: null
    // The swell; without movement a small shift once a minute.
    readonly property var lift: moving && lives ? Life.swell(seconds) : [0.0095 * Math.sin(minute / 9), 0.0165 * Math.sin(minute / 5)]

    // Loaded on its own, so that a fault in it leaves the line and the words on black.
    Loader {
        id: coast
        active: shore.scene !== null
        anchors.fill: parent
        source: "Coast.qml"
        onLoaded: {
            item.scene = Qt.binding(function() { return shore.scene })
            item.lift = Qt.binding(function() { return shore.lift }); item.unit = Qt.binding(function() { return shore.height * 0.42 })
            item.letters = Qt.binding(function() { return shore.letters }); item.seconds = Qt.binding(function() { return shore.seconds })
        }
    }

    function draw(ctx, part, picture) { if (scene) Scene.paint(ctx, scene, picture, letters, part, !lives) }

    // Two sheets, painted every ten seconds and carried by the swell: the times in the sand and the time in the water.
    component Sheet: Canvas {
        property string part
        property var off: [0, 0]
        readonly property real free: Math.ceil(shore.height * 0.03)
        readonly property var redraw: [shore.scene, shore.lives]
        width: shore.width + 2 * free; height: shore.height + 2 * free
        x: shore.lift[0] * shore.height + off[0] - free; y: shore.lift[1] * shore.height + off[1] - free
        smooth: true
        function file(name) { return Qt.resolvedUrl("looks/tubes/small/" + name + ".png") }
        Component.onCompleted: if (part === "water") shore.names.forEach(function(name) { loadImage(file(name)) })
        onImageLoaded: requestPaint()
        onRedrawChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.translate(free, free)
            shore.draw(ctx, part, function(name) { return isImageLoaded(file(name)) ? file(name) : null })
        }
    }
    readonly property var names: ["am", "pm", "digit-colon"].concat([0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map(function(n) { return "digit-" + n }))
    readonly property var follow: moving && lives ? Life.follow(seconds) : [0, 0]
    Sheet { part: "sand"; off: [shore.follow[0] * shore.height * 0.42, shore.follow[1] * shore.height * 0.42] }
    Sheet { part: "water" }

    // Only measures the words and settles what stands where.
    Canvas {
        id: page
        width: 1; height: 1
        readonly property var again: [shore.plan, shore.exact, shore.width, shore.height, shore.letters]
        onAgainChanged: requestPaint()
        onPaint: {
            if (shore.width < 10) return
            var ctx = getContext("2d")
            var measure = function(text, size) { ctx.font = Math.round(size) + "px '" + shore.letters + "'"; return ctx.measureText(text).width * size / Math.round(size) }
            shore.scene = Scene.layout(shore.place, shore.plan, Scene.line(shore.place, shore.exact, shore.width, shore.height), measure)
        }
    }
}
