// The beach from above behind the clock: dunes, sand, the waterline along the tide curve, waves, plankton and now and then a crab.
// The camera glides along the beach; the curve stays. It stays unseen until it has proved that it works.
import QtQuick 2.15
import "coast-life.js" as Life
import "coast-shader.js" as Shader
import "tide-rules.js" as Rules

Item {
    id: coast
    property var curve              // the TideCurve above it
    property var table
    property real unit: 100
    property real seconds: 0
    property real hurry: 1          // the camera's speed; more only to show it in a short film
    property bool works: false      // set by the trial below
    readonly property real west: parent ? parent.x : 0      // where this lies in the picture of the clock
    readonly property real north: parent ? parent.y : 0
    readonly property string look: Shader.source
    readonly property var wash: Life.wash(seconds)
    readonly property real pan: Life.pan(seconds * hurry)
    readonly property var beaches: Rules.beaches(table.place, curve.first, table.minute + curve.ahead)
    function across(minute) { return (curve.x - west + curve.px(minute)) / unit }
    function ends(n) { return n < beaches.length ? [across(beaches[n][0]), across(beaches[n][1])] : [-90, -80] }

    // The curve as one row of colors, for the shader.
    Canvas {
        id: row
        width: 1024; height: 2
        readonly property var redraw: [coast.curve.minute, coast.curve.width, coast.curve.height, coast.curve.y, coast.north, coast.width, coast.height]
        onRedrawChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d"), level = Rules.levels(coast.table.place, coast.curve.first - 600)
            for (var i = 0; i < width; i++) {
                var down = coast.curve.heightAt(level, (i + 0.5) / width * coast.width - coast.curve.x + coast.west) + coast.curve.y - coast.north
                var share = Math.max(0, Math.min(0.999, down / coast.height)) * 255, whole = Math.floor(share)
                ctx.fillStyle = Qt.rgba(whole / 255, share - whole, 0, 1)
                ctx.fillRect(i, 0, 1, height)
            }
        }
    }
    ShaderEffectSource { id: rowRound; visible: false; sourceItem: row; hideSource: true; smooth: true }
    component Tile: Image { visible: false; property string name; source: "looks/coast/" + name + ".png"; smooth: true }
    Tile { id: oceanPicture; name: "ocean" }
    Tile { id: sandPicture; name: "sand" }
    Tile { id: dunesPicture; name: "dunes" }
    Tile { id: foamPicture; name: "foam" }
    component Repeating: ShaderEffectSource { visible: false; hideSource: true; live: false; smooth: true; mipmap: true; wrapMode: ShaderEffectSource.Repeat }
    Repeating { id: oceanRound; sourceItem: oceanPicture }
    Repeating { id: sandRound; sourceItem: sandPicture }
    Repeating { id: dunesRound; sourceItem: dunesPicture; wrapMode: ShaderEffectSource.RepeatHorizontally }
    Repeating { id: foamRound; sourceItem: foamPicture }

    component Water: ShaderEffect {
        blending: false
        fragmentShader: coast.look
        readonly property var one: coast.ends(0)
        readonly property var two: coast.ends(1)
        readonly property var three: coast.ends(2)
        property variant curveTop: rowRound
        property variant ocean: oceanRound
        property variant sandy: sandRound
        property variant dunes: dunesRound
        property variant foam: foamRound
        property size size: Qt.size(coast.width / coast.unit, coast.height / coast.unit)
        property real pan: coast.pan
        property real time: coast.seconds
        property real here: coast.across(coast.table.minute)
        property real calm: (coast.curve.y - coast.north) / coast.unit
        property vector4d beachA: Qt.vector4d(one[0], one[1], two[0], two[1])
        property vector2d beachB: Qt.vector2d(three[0], three[1])
        property vector2d wash: Qt.vector2d(coast.wash[0], coast.wash[1])
    }

    Water { visible: coast.works; anchors.fill: parent }

    // The trial, four pixels large: a shader that fails paints a white box, a good one is dark there.
    Loader { id: small; active: !coast.works && !trial.failed; sourceComponent: Water { width: 4; height: 4 } }
    Canvas {
        id: trial
        visible: small.active; width: 4; height: 4
        property bool failed: false
        property var shot: null
        onPaint: {
            if (picture.status !== Image.Ready || coast.works) return
            var ctx = getContext("2d")
            ctx.reset()
            ctx.drawImage(picture, 0, 0, 4, 4, 0, 0, 4, 4)
            var dots = ctx.getImageData(0, 0, 4, 4).data
            if (dots[0] < 200) coast.works = true; else failed = true
            ctx.reset()
        }
    }
    Image { id: picture; visible: false; onStatusChanged: if (status === Image.Ready) trial.requestPaint() }
    Timer {
        interval: 300; running: coast.GraphicsInfo.api !== GraphicsInfo.Software && small.active
        onTriggered: small.item.grabToImage(function(shot) { trial.shot = shot; picture.source = shot.url })
    }

    Item {
        id: crab
        // On the good stretch of sand if there is one, else where low tide leaves the most sand; never up at the words.
        readonly property var sand: {
            var best = null
            for (var i = 0; i < coast.beaches.length; i++) {
                var a = Math.max(0, coast.curve.px(coast.beaches[i][0])), b = Math.min(coast.curve.width, coast.curve.px(coast.beaches[i][1]))
                if (b - a > 1.7 * width && (!best || b - a > best[1] - best[0])) best = [a, b]
            }
            if (best) return best
            var lows = Rules.turns(coast.table.place, coast.curve.first + 90, coast.table.minute + coast.curve.ahead - 90).filter(function(t) { return !t[1] })
            return lows.length ? [coast.curve.px(lows[0][0]) - 1.4 * width, coast.curve.px(lows[0][0]) + 1.4 * width] : null
        }
        readonly property real room: !sand ? 0 : (sand[1] - sand[0]) * 0.9 / width
        readonly property var now: sand ? Life.crab(coast.seconds, room) : null
        readonly property real middle: !now ? 0 : (sand[0] + sand[1]) / 2 + (now.place - 0.5) * (room - 1.3) * width
        readonly property real lean: now ? (coast.curve.heightAt(null, middle + width / 2) - coast.curve.heightAt(null, middle - width / 2)) / width : 0
        visible: coast.works && now !== null
        width: coast.unit * 0.15; height: width * 0.625
        rotation: Math.atan(lean) * 180 / Math.PI
        x: coast.curve.x - coast.west + middle - width / 2
        y: now ? coast.curve.y - coast.north + coast.curve.heightAt(null, middle) - coast.unit * 0.27 - height / 2 : 0
        opacity: now ? now.up : 0
        clip: true
        Image {
            source: "looks/coast/crab.png"
            width: crab.width * 8; height: crab.height
            x: crab.now ? -crab.now.step * crab.width : 0
            smooth: true; mipmap: true
        }
    }
}
