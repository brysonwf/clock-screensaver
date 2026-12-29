// The beach from above behind the clock: dunes, sand, the waterline along the tide line, waves, plankton, a conch and a crab.
// The camera glides along the beach; the line only swells. It stays unseen until it has proved that it works.
import QtQuick 2.15
import "coast-life.js" as Life
import "coast-shader.js" as Shader
import "shore-scene.js" as Scene

Item {
    id: coast
    property var scene              // shore-scene.js: line and beach
    property var lift: [0, 0]       // the swell, in heights of the screen
    property real unit: 100
    property real seconds: 0
    property string letters
    property bool works: false      // set by the trial below
    readonly property string look: Shader.source
    readonly property var wash: Life.wash(seconds)
    readonly property real pan: Life.pan(seconds)
    readonly property var flow: Life.flow(seconds)
    readonly property var rock: Life.conch(seconds)
    readonly property var shell: scene.conches[0] || { x: -99999, y: 0, turn: 0 }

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
        readonly property var good: coast.scene.beaches.concat([[-99999, -99000], [-99999, -99000]])
        property vector4d beach: Qt.vector4d(good[0][0] / coast.unit, good[0][1] / coast.unit, good[1][0] / coast.unit, good[1][1] / coast.unit)
        property vector2d surge: Qt.vector2d(coast.shell.x / coast.unit + coast.rock.off[0], coast.rock.surge)
        property vector3d wash: Qt.vector3d(coast.wash[0], coast.wash[1], coast.wash[2])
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

    // Conch and crab at the start and end of a good time, on the wave and carried by its swell.
    Repeater {
        model: coast.works ? coast.scene.conches.length : 0
        Image {
            readonly property var spot: coast.scene.conches[index] || { x: -9999, y: 0, turn: 0 }
            source: "looks/coast/conch.png"
            width: Scene.CONCH * coast.height / 1080; height: width; smooth: true; mipmap: true; antialiasing: true
            x: spot.x - width / 2 + coast.lift[0] * coast.height + coast.rock.off[0] * coast.unit; y: spot.y - height / 2 + coast.lift[1] * coast.height + coast.rock.off[1] * coast.unit
            rotation: coast.rock.turn; scale: coast.rock.size
        }
    }
    Repeater {
        model: coast.works ? coast.scene.crabs.length : 0
        Item {
            id: crab
            readonly property var spot: coast.scene.crabs[index] || { x: -9999, y: 0, turn: 0 }
            readonly property var walk: Life.crab(coast.seconds)
            width: Scene.CRAB * coast.height / 1080; height: width * 0.625
            x: spot.x - width / 2 + coast.lift[0] * coast.height + walk.off * coast.unit; y: spot.y - height / 2 + coast.lift[1] * coast.height
            rotation: spot.turn * 57.3
            Item {
                anchors.fill: parent; clip: true; layer.enabled: true; layer.smooth: true
                Image {
                    source: "looks/coast/crab.png"
                    width: crab.width * Life.STEPS; height: crab.height; x: -crab.walk.step * crab.width; smooth: true; mipmap: true
                }
            }
        }
    }
    Repeater {
        model: coast.works ? coast.scene.buoys.length : 0
        Canvas {
            id: drum
            readonly property var spot: coast.scene.buoys[index] || { x: -9999, y: 0, there: 0, title: "", text: "" }
            readonly property var rock: Life.buoy(coast.seconds)
            readonly property var words: [spot.text, coast.letters, width]
            readonly property url file: Qt.resolvedUrl("looks/coast/buoy.png")
            width: Math.round(Scene.BUOY * coast.height / 1080); height: width; smooth: true; antialiasing: true; opacity: spot.there
            x: spot.x - width / 2 + coast.lift[0] * coast.height + rock.off[0] * coast.unit; y: spot.y - height / 2 + coast.lift[1] * coast.height + rock.off[1] * coast.unit
            rotation: rock.turn
            Component.onCompleted: loadImage(file)
            onImageLoaded: requestPaint()
            onWordsChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                if (isImageLoaded(file)) Scene.paintBuoy(ctx, spot, width, file, coast.letters)
            }
        }
    }
}
