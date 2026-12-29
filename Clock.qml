// A clock that glows on a dark screen. "shore": the time and the way to the next good beach time on a living beach; or large digits; or the old round face.
import QtQuick 2.15
import "settings.js" as Settings

Rectangle {
    id: face
    color: "black"
    property date now: new Date()
    // The camera glides along the beach, the water washes, a crab walks by. false = a still picture that costs nothing.
    property bool moving: true
    property real seconds: 0        // the time of the movement
    property int loop: 0            // for a film that repeats after so many seconds
    property bool live: true        // false: the time stands still, for a picture
    // "shore", "digital" or "round". Without a tide table "shore" shows the large digits.
    property string style: "shore"
    property int travel: Settings.travel
    // The folder in looks/ with the pictures: "tubes" (digital only), "lume" (stone, brings a dial and hardly glows) or "uranium".
    property string look: style === "round" ? "lume" : "tubes"
    readonly property bool tubes: look === "tubes"
    readonly property bool stone: look === "lume"
    readonly property string letters: tubes ? "M PLUS 1" : "Liberation Serif"
    readonly property bool shore: style === "shore" && table.known
    readonly property bool digital: style !== "round"
    property color lit: tubes ? "#3d8bf0" : stone ? "#a3cc5c" : "#96ff46"
    property color dim: stone ? "#2b3128" : "#20251f"
    property color sand: "#c9924e"  // the beach lines
    readonly property real dial: Math.min(width, height) * 0.42
    // Beside the round face the tide needs a wide screen; under the digits there is always room.
    readonly property alias tideTable: table
    readonly property bool wide: table.known && (digital || width > 3.6 * dial)
    // How far the picture wanders from its place, and the free edge that is always left.
    readonly property real driftX: dial * (digital ? 0.22 : 0.15)
    readonly property real driftY: digital ? dial * 0.13 : height / 2 - dial * 1.03
    readonly property real edge: dial * 0.12

    TideTable { id: table; now: face.now }

    Timer {
        interval: 55; repeat: true
        running: face.live && face.moving && face.shore && beachClock.item !== null && beachClock.item.lives
        onTriggered: face.seconds = (Date.now() % 86400000) / 1000
    }
    Timer { interval: 1000; running: face.live; repeat: true; onTriggered: face.now = new Date() }

    Loader {
        id: beachClock
        active: face.shore
        anchors.fill: parent
        sourceComponent: Shore {
            place: table.place; now: face.now; travel: face.travel; letters: "M PLUS 1 Medium"
            seconds: face.seconds; moving: face.moving; loop: face.loop
        }
    }

    // Nothing stays in one place for long, so nothing burns into the screen: a few pixels a minute, never the same round twice in a night.
    Item {
        id: stage
        visible: !face.shore
        readonly property real minute: Math.floor(face.now.getTime() / 60000)
        width: face.width; height: face.height
        x: Math.round(face.driftX * Math.sin(minute * 2 * Math.PI / 97))
        y: Math.round(face.driftY * Math.sin(minute * 2 * Math.PI / 61))

        Loader {
            id: clock
            active: !face.shore
            sourceComponent: face.digital ? digits : round
            x: face.digital ? face.width - width - face.driftX - face.edge
                            : (face.wide ? face.width - face.dial * 1.18 : face.width / 2) - width / 2
            y: face.digital ? face.driftY + face.edge : (face.height - height) / 2
        }
        Component {
            id: digits
            DigitalClock {
                now: face.now; look: face.look; lit: face.lit; letters: face.letters; slim: face.tubes
                unit: Math.min(face.dial * 1.35, (face.width - 2 * (face.driftX + face.edge)) / (face.tubes ? 2.25 : 2.1))
            }
        }
        Component {
            id: round
            RoundClock { now: face.now; look: face.look; stone: face.stone; lit: face.lit; dim: face.dim; dial: face.dial }
        }

        // The second thing to see, in sand instead of green: how long until the beach is good, or how long it still is, and from when to when.
        Column {
            id: beach
            visible: face.wide && table.beachLine !== ""
            width: face.digital ? face.width - 2 * (face.driftX + face.edge) : tides.width
            x: face.digital ? clock.x + clock.width - width : tides.x
            y: face.digital ? clock.y + clock.height + face.dial * 0.07 : tides.y + tides.height + face.dial * 0.08
            readonly property real letters: face.digital ? clock.height * 0.18 : face.dial * 0.09
            spacing: -letters * 0.25
            component Line: Text {
                width: parent.width
                horizontalAlignment: face.digital ? Text.AlignRight : Text.AlignHCenter
                fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8
                color: face.sand
                font.family: face.letters; font.weight: face.tubes ? Font.Medium : Font.Bold
            }
            Line { text: table.beachLine; font.pixelSize: beach.letters }
            Line { text: table.beachTime; font.pixelSize: beach.letters * 0.8; opacity: 0.8 }
        }

        Tides {
            id: tides
            visible: !face.digital && face.wide
            table: face.tideTable; lit: face.lit; texture: face.stone ? "looks/" + face.look + "/water.png" : ""
            unit: face.dial * 1.25; letters: Math.max(12, face.dial * 0.042)
            width: face.dial
            x: (clock.x - width) / 2
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
