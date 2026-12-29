// The time in large digits, 12-hour, with a small AM or PM. The digits are pictures (made by render/glass.py), so nothing is painted here.
import QtQuick 2.15

Item {
    id: clock
    property date now
    property string look
    property color lit
    property real unit              // the pictures are drawn for 1000 pixels per unit
    readonly property string time: Qt.formatTime(now, "h:mm AP")
    readonly property string digits: time.split(" ")[0]
    width: row.width + half.width + unit * 0.05
    height: unit * 0.58             // the digits alone, without the soft light around them

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: clock.digits.length
            Item {
                readonly property string sign: clock.digits.charAt(index)
                width: clock.unit * (sign === ":" ? 0.25 : 0.37)
                height: clock.height
                Image {
                    anchors.centerIn: parent
                    source: "looks/" + clock.look + "/digit-" + (parent.sign === ":" ? "colon" : parent.sign) + ".png"
                    width: clock.unit * 0.84; height: clock.unit * 0.96
                    smooth: true; mipmap: true
                }
            }
        }
    }
    Text {
        id: half
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: clock.unit * 0.05
        text: clock.time.split(" ")[1]
        color: clock.lit; opacity: 0.6
        font.family: "Liberation Serif"; font.bold: true; font.pixelSize: clock.unit * 0.17
    }
}
