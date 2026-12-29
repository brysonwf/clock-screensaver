// How the coast moves, plain JavaScript without anything from Qt or KDE. t = seconds; the same t always gives the same picture.
.pragma library

function wave(n) { var v = Math.sin(n * 127.1 + 311.7) * 43758.5453; return v - Math.floor(v) }     // a fixed "random" number for n

// Every movement goes round in 1200 seconds, so nothing jumps after hours and the numbers for the graphics chip stay small.
// For a film that repeats, short = 48: then all goes round in 48 seconds, and what flows one way sways there and back.
var ROUND = 1200
function turn(t, period) { return Math.sin(2 * Math.PI * t / period) }

// The waves: [where they are on their way up the sand and back, how strong they are]. 14 to 18 seconds there and back.
function wash(t) { return [2 * Math.PI * (t % 16) / 16 + 0.6 * turn(t, 48), 0.80 + 0.20 * turn(t, 48)] }

// Everything that stands on the picture rises and sinks like a swell, so nothing burns in: [right, down] in heights of the screen.
function swell(t, short) { return [0.0095 * turn(t, short || ROUND), 0.0125 * turn(t, 24) + 0.0040 * turn(t + 8, 48)] }

// What flows, in rounds of its picture: two layers of water (right, down, right, down), the slow change of the waterline, the glow in the swell.
var RATES = [4, -2, -3, -3, 1.0, 40]
function flow(t, short) {
    return RATES.map(function(n, i) { var way = n * t / ROUND; return short ? n * short / ROUND / (2 * Math.PI) * turn(t + 5 * i, short) : way - Math.floor(way) })
}

// How far the camera has gone along the beach, in dials: ten minutes to the right, ten minutes back, soft where it turns.
var WAY = 8
function pan(t, short) {
    if (short) return 2.05 + 0.30 * turn(t, short)
    return WAY * (0.5 - Math.asin(0.985 * Math.cos(2 * Math.PI * t / ROUND)) / (2 * Math.asin(0.985)))
}

// A crab, about every four minutes: up out of the sand, a walk with stops, some way back, gone. room: how wide the sand is, in crab widths.
// Answer: null, or { place: 0 to 1 across the sand, step: 0 to 7, up: 0 = not there, 1 = there, since: seconds since it came }
var EVERY = 240
function crab(t, room, short) {
    var turn = short ? 0 : Math.floor(t / EVERY), since = short ? t % short - 10 : t - turn * EVERY - 30 * wave(turn) - 20
    var back = wave(turn + 0.3) > 0.5, stay = 26
    if (since < 0 || since > stay) return null
    var walk = stroll(Math.max(0, Math.min(since, stay - 2) - 2.5), turn), far = Math.max(0.5, room - 1.3), there = walk % (2 * far)
    var spot = there < far ? there : 2 * far - there
    return { place: back ? 1 - spot / far : spot / far, step: Math.floor(walk * 7) % 8, since: since, up: Math.min(1, since / 2, (stay - since) / 1.5) }
}
// Distance walked in crab widths: quick for some seconds, then a stop.
function stroll(s, turn) {
    var gone = 0
    for (var n = 0; s > 0 && n < 60; n++) {
        var go = 1.6 + 2.2 * wave(turn + n * 1.7), stop = 0.7 + 2.0 * wave(turn + n * 2.3)
        gone += 0.85 * Math.min(s, go)
        s -= go + stop
    }
    return gone
}
