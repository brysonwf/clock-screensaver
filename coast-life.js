// How the coast moves, plain JavaScript without anything from Qt or KDE. t = seconds; the same t always gives the same picture.
.pragma library

function wave(n) { var v = Math.sin(n * 127.1 + 311.7) * 43758.5453; return v - Math.floor(v) }     // a fixed "random" number for n

// Every movement goes round in 720 seconds, one whole strip of beach at the true speed: nothing ever jumps, a film of 12 minutes repeats without a
// seam, and the numbers for the graphics chip stay small.
var ROUND = 720
function turn(t, period) { return Math.sin(2 * Math.PI * t / period) }

// Three trains of waves, 16, 12 and 24 seconds long: where each is on its way up the sand and back. They overlap and are never quite in step.
function wash(t) {
    return [2 * Math.PI * (t % 16) / 16 + 0.6 * turn(t, 48), 2 * Math.PI * (t % 12) / 12 + 0.5 * turn(t + 11, 48), 2 * Math.PI * (t % 24) / 24 + 0.4 * turn(t + 29, 48)]
}

// Everything that stands on the picture rises and sinks like a swell, so nothing burns in: [right, down] in heights of the screen.
function swell(t) { return [0.0095 * turn(t, ROUND), 0.0125 * turn(t, 24) + 0.0040 * turn(t + 8, 48)] }

// What flows, in rounds of its picture: two layers of water (right, down, right, down), the slow change of the waterline, the glow in the swell.
var RATES = [2, -1, -2, -2, 1, 24]
function flow(t) { return RATES.map(function(n) { var way = n * t / ROUND; return way - Math.floor(way) }) }

// The camera glides to the right without end: how far it is along the strip of beach, in dials of the picture (NEAR = how close the camera is).
var STRIP = 6.4, NEAR = 1.5
function pan(t) { return STRIP * (t % ROUND) / ROUND }
function glided(seconds) { return NEAR * STRIP * seconds / ROUND }

// A crab, every four minutes: up out of the sand, a walk with stops, some way back, gone. room: how wide the sand is, in crab widths.
// Answer: null, or { place: 0 to 1 across the sand, step: 0 to 7, up: 0 = not there, 1 = there, since: seconds since it came }
var EVERY = 240
function crab(t, room) {
    var turn = Math.floor(t / EVERY) % (ROUND / EVERY), since = t % EVERY - 30 * wave(turn) - 20, back = wave(turn + 0.3) > 0.5, stay = 26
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
