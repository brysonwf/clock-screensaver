// The beach from above behind the clock: dunes, sand, the waterline along the tide line, waves, plankton and now and then a crab.
// The camera glides along the beach; the line only swells. It stays unseen until it has proved that it works.
import QtQuick 2.15
import "coast-life.js" as Life
import "coast-shader.js" as Shader

Item {
    id: coast
    property var scene              // shore-scene.js: line and beach
    property real light: 1          // of the good time
    property var lift: [0, 0]       // the swell, in heights of the screen
    property real unit: 100
    property real seconds: 0
    property int loop: 0            // seconds after which a film repeats; 0 = the real thing
    property bool works: false      // set by the trial below
    readonly property string look: Shader.source
    readonly property var wash: Life.wash(seconds)
    readonly property real pan: Life.pan(seconds, loop)
    readonly property var flow: Life.flow(seconds, loop)

    // The line as one row of colors, for the shader.
    Canvas {
        id: row
        width: 1024; height: 2
        readonly property var redraw: [coast.scene, coast.width, coast.height]
        onRedrawChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            for (var i = 0; i < width; i++) {
                var share = Math.max(0, Math.min(0.999, coast.scene.line.y((i + 0.5) / width * coast.width) / coast.height)) * 255, whole = Math.floor(share)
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
        property variant curveTop: rowRound
        property variant ocean: oceanRound
        property variant sandy: sandRound
        property variant dunes: dunesRound
        property variant foam: foamRound
        property size size: Qt.size(coast.width / coast.unit, coast.height / coast.unit)
        property real pan: coast.pan
        property vector4d flow: Qt.vector4d(coast.flow[0], coast.flow[1], coast.flow[2], coast.flow[3])
        property vector2d change: Qt.vector2d(coast.flow[4], coast.flow[5])
        property real here: coast.scene.dot.x / coast.unit
        property vector2d lift: Qt.vector2d(coast.lift[0] * coast.height / coast.unit, coast.lift[1] * coast.height / coast.unit)
        property vector3d beach: coast.scene.beach ? Qt.vector3d(coast.scene.beach[0] / coast.unit, coast.scene.beach[1] / coast.unit, coast.light) : Qt.vector3d(-90, -80, 0)
        property vector2d running: coast.scene.running ? Qt.vector2d(coast.scene.running[0] / coast.unit, coast.scene.running[1] / coast.unit) : Qt.vector2d(-90, -80)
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

    // The crab walks on the good stretch of sand and glides along with it.
    Item {
        id: crab
        readonly property var sand: coast.scene.beach ? [Math.max(coast.width * 0.06, coast.scene.beach[0], coast.scene.time.side === "above" ? coast.scene.time.x + coast.scene.time.wide : 0), Math.min(coast.width * 0.94, coast.scene.beach[1])] : null
        readonly property real room: sand ? (sand[1] - sand[0]) * 0.8 / width : 0
        readonly property var now: room > 1.8 ? Life.crab(coast.seconds, room, coast.loop) : null
        readonly property real middle: now ? (sand[0] + sand[1]) / 2 + (now.place - 0.5) * (room - 1.3) * width : 0
        visible: coast.works && now !== null
        width: coast.unit * 0.17; height: width * 0.625
        x: middle - width / 2 - (now ? (coast.pan - Life.pan(coast.seconds - now.since + 13, coast.loop)) * coast.unit : 0)
        y: now ? coast.scene.line.y(middle) - coast.unit * 0.66 - height / 2 : 0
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
