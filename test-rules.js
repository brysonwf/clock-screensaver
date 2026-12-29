// Tests of tide-rules.js and the sentences of shore-scene.js with made-up tides: node test-rules.js
const fs = require("fs"), path = require("path"), assert = require("assert")
process.env.TZ = "America/New_York"
const load = (file, names, more = "") => new Function("Rules", fs.readFileSync(path.join(__dirname, file), "utf8").replace(/^\.\w+.*$/gm, "") + `;return {${names}}`)
const Rules = load("tide-rules.js", "beaches,turns,nextBeach,clock,day,span,levels,USUAL")(), Scene = load("shore-scene.js", "plan,line,layout")(Rules)
const at = text => new Date(text).getTime() / 60000, offset = m => -new Date(m * 60000).getTimezoneOffset()
function place(tides, more) {           // tides: [time, 1 = high]; daylight 7:15 to 17:05 on every day around them
    const sun = [], first = at(tides[0][0])
    for (let day = -1; day < 12; day++) {
        const d = new Date(first * 60000); d.setDate(d.getDate() + day)
        sun.push([[7, 15], [17, 5]].map(t => new Date(d.getFullYear(), d.getMonth(), d.getDate(), ...t).getTime() / 1000))
    }
    return { tides: tides.map(t => [at(t[0]) * 60, t[1], t[1] ? 5 : 0]), sun, before: 150, after: 90, offset, ...more }
}
const say = (p, when, travel = 20) => Scene.plan(p, at(when), travel).words[0]
const winter = place([["2026-12-28T05:00", 1], ["2026-12-28T12:00", 0], ["2026-12-28T18:00", 1], ["2026-12-29T00:20", 0], ["2026-12-29T06:30", 1], ["2026-12-29T12:50", 0], ["2026-12-29T19:00", 1]])

assert.strictEqual(say(winter, "2026-12-28T08:10"), "Leave in 1 hour")                      // 9:30 minus 20 minutes
assert.strictEqual(say(winter, "2026-12-28T08:10", 0), "Beach in 1 hour and 20 minutes")
assert.strictEqual(say(winter, "2026-12-28T09:09"), "Leave in 1 minute")
assert.strictEqual(say(winter, "2026-12-28T09:10"), "Leave now")
assert.strictEqual(say(winter, "2026-12-28T11:59"), "Leave now")
assert.strictEqual(say(winter, "2026-12-28T11:59", 0), "Best time now")
assert.strictEqual(say(winter, "2026-12-28T12:00"), "Best beach time tomorrow at 10:20 AM") // at the minute of the tide; the low after midnight is skipped
assert.deepStrictEqual(Scene.plan(winter, at("2026-12-28T12:30"), 20).running.slice(0, 2), [at("2026-12-28T09:30"), at("2026-12-28T13:30")])
assert.strictEqual(Scene.plan(winter, at("2026-12-28T13:30"), 20).running, null)
assert.strictEqual(say(winter, "2026-12-28T23:59"), "Best beach time tomorrow at 10:20 AM")
assert.strictEqual(say(winter, "2026-12-29T00:01"), "Leave in 9 hours and 59 minutes")      // over midnight

// Clocks go forward on 2027-03-14 at 2:00: the hour is missing from the countdown, the times on the clock are right.
const spring = place([["2027-03-13T18:00", 1], ["2027-03-14T00:10", 1], ["2027-03-14T11:00", 0], ["2027-03-14T17:00", 1]])
assert.strictEqual(say(spring, "2027-03-14T01:30"), "Leave in 5 hours and 40 minutes")      // 8:30 minus 0:20 minus 1:30 minus the missing hour
assert.strictEqual(Rules.clock(spring, Rules.nextBeach(spring, at("2027-03-14T01:30"))[0]), "8:30 AM")

// One low tide a day; high tide counts; own hours; too little daylight.
const gulf = place([["2026-12-27T22:00", 1], ["2026-12-28T10:00", 0], ["2026-12-28T23:00", 1], ["2026-12-29T11:00", 0], ["2026-12-30T00:00", 1]])
assert.strictEqual(say(gulf, "2026-12-28T10:00"), "Best beach time tomorrow at 8:30 AM")
const high = place([["2026-12-28T06:00", 0], ["2026-12-28T12:00", 1], ["2026-12-28T18:00", 0], ["2026-12-29T00:20", 1], ["2026-12-29T06:30", 0]], { high: true, ...Rules.USUAL.high })
assert.strictEqual(say(high, "2026-12-28T09:10"), "Leave in 1 hour")
assert.strictEqual(say({ ...winter, notBefore: 600 }, "2026-12-28T08:40"), "Leave in 1 hour")
assert.strictEqual(Rules.beaches({ ...winter, notAfter: 590 }, at("2026-12-28T00:00"), at("2026-12-28T23:00")).length, 0)    // 20 minutes are too few
const late = place([["2026-12-28T12:00", 1], ["2026-12-28T18:30", 0], ["2026-12-29T00:30", 1], ["2026-12-29T07:00", 0], ["2026-12-29T19:20", 0], ["2026-12-30T07:40", 0]])
assert.strictEqual(say(late, "2026-12-28T17:04"), "Leave now")                              // the tide comes after sunset: until the end of the good time
assert.strictEqual(say(late, "2026-12-28T17:05"), "Best beach time tomorrow at 7:15 AM")

// Every minute of a day: the time always finds a place inside the safe area, and no word leaves the screen.
const measure = (text, size) => text.length * size * 0.56
for (const p of [winter, late]) for (let m = at("2026-12-28T05:10"), side = ""; m < at("2026-12-29T06:50"); m++) {
    const plan = Scene.plan(p, m, 20), s = Scene.layout(p, plan, Scene.line(p, m, plan.span, 1920, 1080), measure, side)
    side = s.time.side
    assert(s.time.fits, "no room for the time at " + new Date(m * 60000))
    s.runs.forEach(run => run.letters.forEach(l => assert(l.x > 90 && l.x < 1830 && l.y > 60 && l.y < 1020, `letter outside at ${new Date(m * 60000)}: ${l.x} ${l.y}`)))
}
console.log("all rules right")
