// How the coast moves, plain JavaScript without anything from Qt or KDE. t = seconds; the same t always gives the same picture.
.pragma library

function wave(n) { var v = Math.sin(n * 127.1 + 311.7) * 43758.5453; return v - Math.floor(v) }     // a fixed "random" number for n

// The waves: [where they are on their way up the sand and back, how strong they are]. 14 to 18 seconds there and back.
function wash(t) {
    return [2 * Math.PI * t / 16 + 0.6 * Math.sin(2 * Math.PI * t / 47), 0.80 + 0.20 * Math.sin(2 * Math.PI * t / 61)]
}

// How far the camera has gone along the beach, in dials: ten minutes to the right, ten minutes back, soft where it turns.
var WAY = 8, ROUND = 1200
function pan(t) { return WAY * (0.5 - Math.asin(0.985 * Math.cos(2 * Math.PI * t / ROUND)) / (2 * Math.asin(0.985))) }

// A crab, about every four minutes: up out of the sand, a walk with stops, some way back, gone. room: how wide the sand is, in crab widths.
// Answer: null, or { place: 0 to 1 across the sand, step: 0 to 7, up: 0 = not there, 1 = there }
var EVERY = 240
function crab(t, room) {
    var turn = Math.floor(t / EVERY), since = t - turn * EVERY - 30 * wave(turn) - 20, back = wave(turn + 0.3) > 0.5, stay = 26
    if (since < 0 || since > stay) return null
    var walk = stroll(Math.max(0, Math.min(since, stay - 2) - 2.5), turn), far = Math.max(0.5, room - 1.3), there = walk % (2 * far)
    var spot = there < far ? there : 2 * far - there
    return { place: back ? 1 - spot / far : spot / far, step: Math.floor(walk * 7) % 8, up: Math.min(1, since / 2, (stay - since) / 1.5) }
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
