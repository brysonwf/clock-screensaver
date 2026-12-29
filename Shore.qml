// The beach clock: one picture of the beach from above whose waterline is the tide from now to the end of the next good beach time.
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
    property int loop: 0            // for a film that repeats after so many seconds
    property string letters
    readonly property bool lives: coast.item !== null && coast.item.works
    readonly property int minute: Math.floor(now.getTime() / 60000)
    readonly property real exact: Math.floor(now.getTime() / 10000) / 6      // the line moves on every ten seconds, by less than a pixel or two
    readonly property var plan: Scene.plan(place, minute, travel)
    property var shown: null        // the plan on the screen
    property var next: null
    property real span: 480         // minutes on the screen
    property real words: 1          // strength of the letters
    property var scene: null
    // The swell; without movement a small shift once a minute.
    readonly property var lift: moving && lives ? Life.swell(seconds, loop) : [0.0095 * Math.sin(minute / 9), 0.0165 * Math.sin(minute / 5)]
    onPlanChanged: turnTo()
    onLivesChanged: page.requestPaint()
    onExactChanged: page.requestPaint()
    onSpanChanged: page.requestPaint()
    onWordsChanged: page.requestPaint()

    // Another good time takes over: one slow glide. Within the same one the picture only narrows, minute by minute.
    function turnTo() {
        if (takeover.running) { next = plan; return }
        if (shown && shown.beach && plan.beach && shown.beach[0] !== plan.beach[0] && moving) { next = plan; takeover.start(); return }
        shown = plan; span = plan.span
        page.requestPaint()
    }
    ParallelAnimation {
        id: takeover
        NumberAnimation { target: shore; property: "span"; to: shore.next ? shore.next.span : 480; duration: 10000; easing.type: Easing.InOutSine }
        SequentialAnimation {
            NumberAnimation { target: shore; property: "words"; to: 0; duration: 4500 }
            ScriptAction { script: { shore.shown = shore.next; page.requestPaint() } }
            NumberAnimation { target: shore; property: "words"; to: 1; duration: 5500 }
        }
    }

    // Loaded on its own, so that a fault in it leaves the line and the words on black.
    Loader {
        id: coast
        active: shore.scene !== null
        anchors.fill: parent
        source: "Coast.qml"
        onLoaded: {
            item.scene = Qt.binding(function() { return shore.scene }); item.light = Qt.binding(function() { return shore.words })
            item.lift = Qt.binding(function() { return shore.lift }); item.unit = Qt.binding(function() { return shore.height * 0.42 })
            item.seconds = Qt.binding(function() { return shore.seconds }); item.loop = Qt.binding(function() { return shore.loop })
        }
    }

    // The line, the dot and all words: painted every ten seconds, carried by the swell as one piece.
    Canvas {
        id: page
        readonly property real free: Math.ceil(shore.height * 0.03)
        readonly property var names: ["am", "pm", "digit-colon"].concat([0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map(function(n) { return "digit-" + n }))
        property string side: ""
        width: shore.width + 2 * free; height: shore.height + 2 * free
        x: shore.lift[0] * shore.height - free; y: shore.lift[1] * shore.height - free
        smooth: true
        function file(name) { return Qt.resolvedUrl("looks/tubes/small/" + name + ".png") }
        Component.onCompleted: names.forEach(function(name) { loadImage(file(name)) })
        onImageLoaded: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            if (!shore.shown || shore.width < 10) return
            var ctx = getContext("2d")
            ctx.reset()
            ctx.translate(free, free)
            var measure = function(text, size) { ctx.font = Math.round(size) + "px '" + shore.letters + "'"; return ctx.measureText(text).width * size / Math.round(size) }
            var line = Scene.line(shore.place, shore.exact, shore.span, shore.width, shore.height)
            var scene = Scene.layout(shore.place, shore.shown, line, measure, side)
            side = scene.time.side
            Scene.paint(ctx, scene, function(name) { return isImageLoaded(file(name)) ? file(name) : null }, shore.letters, shore.words, !shore.lives)
            shore.scene = scene
        }
    }
}
