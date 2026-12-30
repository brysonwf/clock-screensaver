// How the coast moves, plain JavaScript without anything from Qt or KDE. t = seconds; the same t always gives the same picture.
.pragma library

// Every movement goes round in 480 seconds, one whole strip of beach at the true speed: nothing ever jumps, a film of 8 minutes repeats without a
// seam, and the numbers for the graphics chip stay small.
var ROUND = 480
function turn(t, period) { return Math.sin(2 * Math.PI * t / period) }

// Three trains of waves, 16, 12 and 24 seconds long: where each is on its way up the sand and back. They overlap and are never quite in step.
function wash(t) {
    return [2 * Math.PI * (t % 16) / 16 + 0.6 * turn(t, 48), 2 * Math.PI * (t % 12) / 12 + 0.5 * turn(t + 11, 48), 2 * Math.PI * (t % 24) / 24 +
            0.4 * turn(t + 29, 48)]
}

// Everything that stands on the picture rises and sinks like a swell, so nothing burns in: [right, down] in heights of the screen.
function swell(t) { return [0.0095 * turn(t, ROUND), 0.0125 * turn(t, 24) + 0.0040 * turn(t + 8, 48)] }

// What flows, in rounds of its picture: two layers of water (right, down, right, down), the slow change of the waterline, the glow in the swell.
var RATES = [2, -1, -2, -2, 1, 16]
function flow(t) { return RATES.map(function(n) { var way = n * t / ROUND; return way - Math.floor(way) }) }

// The camera glides to the right without end: how far it is along the strip of beach, in dials of the picture (NEAR = how close the camera is).
var STRIP = 6.4, NEAR = 1.5
function pan(t) { return STRIP * (t % ROUND) / ROUND }

// The crab keeps its place on the wave: it walks as fast as the sand glides away below it. Now and then it rests, is carried along and catches up.
// Answer: { off: how far it has been carried, in dials; step: which picture of its walk, 0 to STEPS - 1 }. A step takes 0.06 dials.
var STEPS = 16, REST = 48, STEP = 0.06
function crab(t) {
    var pace = NEAR * STRIP / ROUND, now = t % REST, behind = now < 30 ? 0 : now < 34 ? now - 30 : now < 38 ? 38 - now : 0
    return { off: -behind * pace, step: Math.floor(((t % ROUND) - behind) * pace / STEP * STEPS + 0.001) % STEPS }
}
// The conch lies on the sand and glides away with it, until a wave picks it up, turns it, carries it back and sets it down: every 12 seconds, in four different
// ways.
// Answer: { off: [right, down] in dials, turn: degrees, size, surge: how strongly the wave comes in at its place, 0 to 1 }
var CARRY = 12
function wave(n) { var v = Math.sin(n * 127.1 + 311.7) * 43758.5453; return v - Math.floor(v) }     // a fixed "random" number for n
function conch(t) {
    var pace = NEAR * STRIP / ROUND, now = t % CARRY, n = Math.floor((t % ROUND) / CARRY), share = Math.max(0, now - 7) / 5, far =
            share * share * (3 - 2 * share)
    var lie = function(k) { return 34 * wave(k % 4 + 3) - 17 }, afloat = Math.sin(Math.PI * share), come = ((now + 6) % CARRY) / 8
    return {
        off: [pace * (3.5 - now + CARRY * far), -0.045 * afloat], size: 1 + 0.06 * afloat, turn: lie(n) + (lie(n + 1) - lie(n)) * far +
                9 * Math.sin(2 * Math.PI * share) * afloat,
        surge: come < 1 ? Math.pow(Math.sin(Math.PI * come), 2) : 0
    }
}
// The buoy rocks in the swell: [right, down] in dials, turn in degrees.
function buoy(t) { return { off: [0.016 * turn(t, 24) + 0.007 * turn(t + 4, 16), 0.016 * turn(t + 2, 12) + 0.008 * turn(t, 16)], turn: 2.2 * turn(t, 12) +
                1.4 * turn(t + 3, 16) } }
// The times in the sand follow their markers, but slowly and only a little: [right, down] in dials.
function follow(t) { return [0.022 * turn(t, 48) + 0.008 * turn(t + 9, 24), 0.010 * turn(t + 20, 48)] }
