// What tides.js says about now, worked out by tide-rules.js. Shows nothing itself.
import QtQuick 2.15
import "tides.js" as Table
import "tide-rules.js" as Rules

QtObject {
    property date now
    // Prime time on the beach: this many minutes before and after low tide.
    property int before: 150
    property int after: 90
    readonly property var place: ({
        tides: Table.list, sun: Table.sun, before: before, after: after,
        offset: function(minute) { return -new Date(minute * 60000).getTimezoneOffset() }
    })
    readonly property int minute: Math.floor(now.getTime() / 60000)
    readonly property int next: Rules.next(place, minute)
    readonly property bool known: next > 0
    readonly property string turn: known ? (place.tides[next][1] ? "high tide " : "low tide ") + Rules.clock(place, place.tides[next][0] / 60) : ""
    readonly property real level: known ? Rules.levels(place, minute)(minute) : 0
    readonly property var beach: known ? Rules.beaches(place, minute, minute + 7 * 1440)[0] || null : null
    readonly property string beachLine: Rules.beachLine(beach, minute)
    readonly property string beachTime: Rules.beachTime(place, beach, minute)
}
