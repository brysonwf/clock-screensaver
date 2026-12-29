// The rules for the tide curve and the beach time, plain JavaScript without anything from Qt or KDE, so other programs can use the file as it is.
// Everything that depends on the place comes in as one object:
//   tides:  [[seconds since 1970, 1 = high or 0 = low, height], ...] in order of time; the height may be missing
//   sun:    [[sunrise, sunset], ...] in seconds since 1970; a day without them has no beach time
//   offset: function(minutes since 1970) -> minutes the local clock is ahead of UTC at that time
//   before, after: how many minutes around the tide the beach is good
//   high: true if high tide counts instead of low; notBefore, notAfter: wanted hours as minutes of the day; all three may be missing
// It does not matter how many tides a day has or how small they are. Times go in and out as minutes since 1970.
.pragma library

function height(place, i) { var t = place.tides[i]; return t.length > 2 ? t[2] : t[1] }

// Index of the first tide after a time, or -1 if the table does not cover it.
function next(place, minute) {
    for (var i = 0; i < place.tides.length; i++)
        if (place.tides[i][0] > minute * 60) return i > 0 ? i : -1
    return -1
}

// Lowest and highest water of the whole table.
function range(place) {
    var low = Infinity, high = -Infinity
    for (var i = 0; i < place.tides.length; i++) { low = Math.min(low, height(place, i)); high = Math.max(high, height(place, i)) }
    return [low, high]
}

// Between two tides the water follows half a cosine. The answer is a function: minute -> 0 (lowest) to 1 (highest water), -1 outside the table.
function levels(place, first) {
    var span = range(place), size = span[1] - span[0], i = Math.max(1, next(place, first))
    return function(minute) {
        var t = place.tides, now = minute * 60
        while (i > 1 && t[i - 1][0] > now) i--
        while (i < t.length && t[i][0] <= now) i++
        if (i >= t.length || t[i - 1][0] > now) return -1
        var share = (now - t[i - 1][0]) / (t[i][0] - t[i - 1][0]), from = height(place, i - 1), to = height(place, i)
        return size > 0 ? (from + (to - from) * (1 - Math.cos(Math.PI * share)) / 2 - span[0]) / size : 0.5
    }
}

// Highs and lows between two times: [minute, 1 = high]
function turns(place, first, last) {
    return place.tides.filter(function(t) { return t[0] >= first * 60 && t[0] <= last * 60 }).map(function(t) { return [t[0] / 60, t[1]] })
}

// Usual good times: minutes before and after the tide that counts.
var USUAL = { low: { before: 150, after: 90 }, high: { before: 90, after: 90 } }
var LEAST = 30      // a good time shorter than this is none

// Every good beach time that touches the span, around the tide that counts, in daylight and in the wanted hours: [start, end, tide] in minutes.
function beaches(place, first, last) {
    var found = []
    turns(place, first - place.after, last + place.before).forEach(function(turn) {
        if (turn[1] !== (place.high ? 1 : 0)) return
        place.sun.forEach(function(day) {
            var from = day[0] / 60, until = day[1] / 60, midnight = Math.floor((from + place.offset(from)) / 1440) * 1440 - place.offset(from)
            if (place.notBefore) from = Math.max(from, midnight + place.notBefore)
            if (place.notAfter) until = Math.min(until, midnight + place.notAfter)
            var start = Math.ceil(Math.max(from, turn[0] - place.before) / 5) * 5
            var end = Math.floor(Math.min(until, turn[0] + place.after) / 5) * 5
            if (end - start >= LEAST && end > first && start < last) found.push([start, end, turn[0]])
        })
    })
    return found
}
// The one to count down to: once its tide has passed, the next one takes over.
function nextBeach(place, minute) {
    return beaches(place, minute, minute + 14400).filter(function(b) { return minute < Math.min(b[1], Math.max(b[0], b[2])) })[0] || null
}

function local(place, minute) { return new Date((minute + place.offset(minute)) * 60000) }     // read it with getUTC...
function clock(place, minute) {
    var t = local(place, minute), h = t.getUTCHours(), m = t.getUTCMinutes()
    return (h % 12 || 12) + ":" + (m < 10 ? "0" : "") + m + (h < 12 ? " AM" : " PM")
}

function count(n, word) { return n + " " + word + (n === 1 ? "" : "s") }
function span(minutes) {
    var h = Math.floor(minutes / 60), m = minutes % 60
    return (h ? count(h, "hour") : "") + (h && m ? " and " : "") + (m || !h ? count(m, "minute") : "")
}
function beachLine(beach, minute) {
    if (!beach) return ""
    return minute < beach[0] ? "Beach in " + span(beach[0] - minute) : "Beach now, " + span(beach[1] - minute) + " left"
}
// The name of the day of a time, seen from now; empty for today.
function day(place, when, minute) {
    var start = local(place, when), days = Math.floor(start.getTime() / 86400000) - Math.floor(local(place, minute).getTime() / 86400000)
    return days < 1 ? "" : days === 1 ? "tomorrow" : ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][start.getUTCDay()]
}
// From when to when, with the day if it is not today.
function beachTime(place, beach, minute) {
    if (!beach) return ""
    var name = day(place, beach[0], minute)
    return (name ? name + ", " : "") + clock(place, beach[0]) + " to " + clock(place, beach[1])
}
