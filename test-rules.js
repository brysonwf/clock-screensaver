// Tests of tide-rules.js and the places in shore-scene.js with made-up tides: node test-rules.js
const fs = require("fs"), path = require("path"), assert = require("assert")
process.env.TZ = "America/New_York"
const load = (file, names, more = "") => new Function("Rules", fs.readFileSync(path.join(__dirname, file), "utf8").replace(/^\.\w+.*$/gm, "") +
        `;return {${names}}`)
const Rules = load("tide-rules.js", "beaches,turns,nextBeach,clock,day,span,levels,USUAL")(), Scene =
        load("shore-scene.js", "plan,line,layout,TOP,BOTTOM")(Rules)
const at = text => new Date(text).getTime() / 60000, offset = m => -new Date(m * 60000).getTimezoneOffset()
function place(tides, more) {           // tides: [time, 1 = high]; daylight 7:15 to 17:05 on every day around them
    const sun = [], first = at(tides[0][0])
    for (let day = -1; day < 12; day++) {
        const d = new Date(first * 60000); d.setDate(d.getDate() + day)
        sun.push([[7, 15], [17, 5]].map(t => new Date(d.getFullYear(), d.getMonth(), d.getDate(), ...t).getTime() / 1000))
    }
    return { tides: tides.map(t => [at(t[0]) * 60, t[1], t[1] ? 5 : 0]), sun, before: 150, after: 90, offset, ...more }
}
const say = (p, when, travel = 20) => Scene.plan(p, at(when), travel).leave - at(when)          // so many minutes until one has to leave
const winter = place([["2026-12-27T22:50", 0], ["2026-12-28T05:00", 1], ["2026-12-28T12:00", 0], ["2026-12-28T18:00", 1], ["2026-12-29T00:20", 0],
        ["2026-12-29T06:30", 1], ["2026-12-29T12:50", 0], ["2026-12-29T19:00", 1]])

assert(say(winter, "2026-12-28T08:10"), 60)                      // 9:30 minus 20 minutes
assert.strictEqual(say(winter, "2026-12-28T08:10", 0), 80)
assert.strictEqual(say(winter, "2026-12-28T09:09"), 1)
assert.strictEqual(say(winter, "2026-12-28T09:10") <= 0, true)
assert(say(winter, "2026-12-28T11:59") <= 0)
assert(say(winter, "2026-12-28T11:59", 0) <= 0)
assert.strictEqual(say(winter, "2026-12-28T12:00"), 1320)          // at the minute of the tide; the low after midnight is skipped
assert.strictEqual(say(winter, "2026-12-28T23:59"), 601)
assert.strictEqual(say(winter, "2026-12-29T00:01"), 599)      // over midnight

// Clocks go forward on 2027-03-14 at 2:00: the hour is missing from the countdown, the times on the clock are right.
const spring = place([["2027-03-13T18:00", 1], ["2027-03-14T00:10", 1], ["2027-03-14T11:00", 0], ["2027-03-14T17:00", 1]])
assert.strictEqual(say(spring, "2027-03-14T01:30"), 340)      // 8:30 minus 0:20 minus 1:30 minus the missing hour
assert.strictEqual(Rules.clock(spring, Rules.nextBeach(spring, at("2027-03-14T01:30"))[0]), "8:30 AM")

// One low tide a day; high tide counts; own hours; too little daylight.
const gulf = place([["2026-12-27T22:00", 1], ["2026-12-28T10:00", 0], ["2026-12-28T23:00", 1], ["2026-12-29T11:00", 0], ["2026-12-30T00:00", 1]])
assert(say(gulf, "2026-12-28T10:00"), 1330)
const high = place([["2026-12-28T06:00", 0], ["2026-12-28T12:00", 1], ["2026-12-28T18:00", 0], ["2026-12-29T00:20", 1], ["2026-12-29T06:30", 0]],
        { high: true, ...Rules.USUAL.high })
assert.strictEqual(say(high, "2026-12-28T09:10"), 60)
assert.strictEqual(say({ ...winter, notBefore: 600 }, "2026-12-28T08:40"), 60)
assert.strictEqual(Rules.beaches({ ...winter, notAfter: 590 }, at("2026-12-28T00:00"), at("2026-12-28T23:00")).length, 0)    // 20 minutes are too few
const late = place([["2026-12-27T23:30", 1], ["2026-12-28T05:50", 0], ["2026-12-28T12:00", 1], ["2026-12-28T18:30", 0], ["2026-12-29T00:30", 1],
        ["2026-12-29T07:00", 0], ["2026-12-29T19:20", 0], ["2026-12-30T07:40", 0]])
assert.strictEqual(say(late, "2026-12-28T17:04") <= 0, true)                              // the tide comes after sunset: until the end of the good time
assert.strictEqual(say(late, "2026-12-28T17:05"), 830)

// Every minute of a day: the time always finds a place inside the safe area, and no word leaves the screen.
const measure = (text, size) => text.length * size * 0.56
for (const p of [winter, late]) for (let m = at("2026-12-28T05:10"); m < at("2026-12-29T04:50"); m++) {
    const s = Scene.layout(p, Scene.plan(p, m, 20), Scene.line(p, m, 1920, 1080), measure), when = new Date(m * 60000), t = s.time
    assert(t.x > 96 && t.y + t.high < 1008, `the time leaves the screen at ${when}: ${t.y + t.high}`)
    for (let x = t.x; x < t.x + t.wide; x += 5) assert(s.line.y(x) + 40 < t.y, "the time is not in the water at " + when)
    if (s.mark) assert(s.mark.y < s.line.y(s.mark.x) - 60, "the footprints are not in the sand at " + when)
    s.runs.forEach(run => run.letters.forEach(l => {
        assert(l.x > 90 && l.x < 1850 && l.y > 50 && l.y < 1020, `letter outside at ${when}: ${l.x} ${l.y}`)
        assert(l.y < s.line.y(l.x) - 50, "a word is not in the sand at " + when)
    }))
    s.buoys.forEach(b => assert(b.x - 160 > t.x + t.wide - 10 && b.x + 160 < 1830 && b.y + 90 < 1045, `the buoy is in the way at ${when}: ${b.x} ${b.y}`))
    assert(s.runs.length > 0, "no beach time on the screen at " + when)
    s.runs.forEach((a, i) => s.runs.slice(i + 1).forEach(b => a.letters.forEach(l => b.letters.forEach(k =>
        assert(Math.hypot(l.x - k.x, l.y - k.y) > 26, "two times lie on each other at " + when)))))
}
// The highest water of the year, the longest tongue and the swell on top, stays 40 pixels below the lowest plank, post and blade of grass.
const shader = fs.readFileSync(path.join(__dirname, "coast-shader.js"), "utf8"), number = (text, form) => Number(text.match(form)[1])
const Life = load("coast-life.js", "swell")(), dial = 0.42 * 1080, end =
        0.5 - number(fs.readFileSync(path.join(__dirname, "render/dunes.py"), "utf8"), /^END = (\S+)/m) / 1.6
const lowest = (end - number(shader, /land2\.y \/ 1\.28 \+ ([\d.]+)/)) * 1.28 * 1.5 * dial
const tongue = Math.max(...[...shader.matchAll(/tongues\(bent [^)]*?, wash\.\w, ([\d.]+)/g)].map(m => Number(m[1])))
let up = 0
for (let t = 0; t < 480; t += 0.25) up = Math.max(up, -Life.swell(t)[1] * 1080)
const highest = Scene.TOP * 1080 - up - (tongue + 0.02 + 0.006) * dial      // 0.02: unevenness of the edge, 0.006: its soft rim
console.log(`lowest thing on the dunes ${lowest.toFixed(0)}, highest water ${highest.toFixed(0)} of 1080`)
assert(tongue > 0.1 && highest - lowest >= 40, "the water comes too near to the dunes")
console.log("all rules right")
