// A clock that glows on an almost black screen, the time until the beach is good, and a small tide: large digits in the
// top right corner, or the old round face.
import QtQuick 2.15

Rectangle {
    id: face
    color: "black"
    property date now: new Date()
    property bool live: true        // false: the time stands still, for a picture
    // "digital" or "round"
    property string style: "digital"
    // The folder in looks/ with the pictures. Stone looks bring a dial and hardly glow.
    property string look: "lume"
    readonly property bool stone: look !== "uranium"
    readonly property bool digital: style !== "round"
    property color lit: stone ? "#a3cc5c" : "#96ff46"
    property color dim: stone ? "#2b3128" : "#20251f"
    property color sand: "#c9924e"  // the beach lines
    readonly property real dial: Math.min(width, height) * 0.42
    // Beside the round face the tide needs a wide screen; under the digits there is always room.
    readonly property bool wide: tides.visible && (digital || width > 3.6 * dial)
    // How far the picture wanders from its place, and the free edge that is always left.
    readonly property real driftX: dial * (digital ? 0.22 : 0.15)
    readonly property real driftY: digital ? dial * 0.20 : height / 2 - dial * 1.03
    readonly property real edge: dial * 0.12

    Timer { interval: 1000; running: face.live; repeat: true; onTriggered: face.now = new Date() }

    // Nothing stays in one place for long, so nothing burns into the screen: a few pixels a minute, never the same round twice in a night.
    Item {
        id: stage
        readonly property real minute: Math.floor(face.now.getTime() / 60000)
        width: face.width; height: face.height
        x: Math.round(face.driftX * Math.sin(minute * 2 * Math.PI / 97))
        y: Math.round(face.driftY * Math.sin(minute * 2 * Math.PI / 61))

        Loader {
            id: clock
            sourceComponent: face.digital ? digits : round
            x: face.digital ? face.width - width - face.driftX - face.edge
                            : (face.wide ? face.width - face.dial * 1.18 : face.width / 2) - width / 2
            y: face.digital ? face.driftY + face.edge : (face.height - height) / 2
        }
        Component {
            id: digits
            DigitalClock { now: face.now; look: face.look; lit: face.lit; unit: Math.min(face.dial * 1.55, (face.width - 2 * (face.driftX + face.edge)) / 2.1) }
        }
        Component {
            id: round
            RoundClock { now: face.now; look: face.look; stone: face.stone; lit: face.lit; dim: face.dim; dial: face.dial }
        }

        // The second thing to see, in sand instead of green: how long until the beach is good, or how long it still is, and from when to when.
        Column {
            id: beach
            visible: face.wide && tides.beachLine !== ""
            width: face.digital ? face.width - 2 * (face.driftX + face.edge) : tides.width
            x: face.digital ? clock.x + clock.width - width : tides.x
            y: face.digital ? clock.y + clock.height + face.dial * 0.10 : tides.y + tides.height + face.dial * 0.08
            readonly property real letters: face.digital ? clock.height * 0.18 : face.dial * 0.09
            component Line: Text {
                width: parent.width
                horizontalAlignment: face.digital ? Text.AlignRight : Text.AlignHCenter
                fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8
                color: face.sand
                font.family: "Liberation Serif"; font.bold: true
            }
            Line { text: tides.beachLine; font.pixelSize: beach.letters }
            Line { text: tides.beachTime; font.pixelSize: beach.letters * 0.8; opacity: 0.8 }
        }

        Tides {
            id: tides
            now: face.now; lit: face.lit; texture: face.stone ? "looks/" + face.look + "/water.png" : ""
            unit: face.dial * (face.digital ? 0.45 : 1.25)
            letters: Math.max(12, face.dial * 0.042)
            width: face.dial * (face.digital ? 0.55 : 1)
            x: face.digital ? face.driftX + face.edge : (clock.x - width) / 2
            y: face.digital ? face.height - height - face.driftY - face.edge : (face.height - height) / 2
            opacity: face.wide ? (face.digital ? 0.7 : 1) : 0
        }
    }
}
