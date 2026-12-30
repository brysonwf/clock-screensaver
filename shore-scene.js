// What stands on the beach picture and where: the waterline, the time at the dot, a buoy at the start of the good time and a crab at its end.
// Plain JavaScript that draws on a 2D canvas, so the lock screen (Qt) and a web page share it. Lengths in pixels of the screen.
.pragma library
.import "tide-rules.js" as Rules

var BACK = 0.10, HOURS = 8.5         // where now stands across the screen, and how many hours are on it: always the same, nothing zooms
var TOP = 0.305, BOTTOM = 0.79      // where the highest and lowest tide of the year lie: dunes and fence stay dry, the time fits below
var SAND = "#f0b878", CALM = "#d3a26c", LIGHT = "#ffe2b4", BLUE = "#3d8bf0"
var CONCH = 130, CRAB = 170, BUOY = 340         // how wide they are at 1080

// What counts now: the next good time and when to leave for it. travel: minutes to the beach.
function plan(place, minute, travel) {
    var beach = Rules.nextBeach(place, minute)
    return { beach: beach, leave: beach ? beach[0] - travel : 0, travel: travel }
}

// The waterline: at the dot stands now. minute may have a fraction; W, H = the screen. The height is the same all year.
function line(place, minute, W, H) {
    var span = HOURS * 60, first = minute - BACK * span, level = Rules.levels(place, first - 600), top = TOP * H, bottom = BOTTOM * H
    return {
        x: function(m) { return (m - first) / span * W },
        y: function(px) { var share = level(first + px / W * span); return share < 0 ? (top + bottom) / 2 : bottom - (bottom - top) * share },
        W: W, H: H, minute: minute, first: first, last: first + span
    }
}

// A way beside the line at a constant distance, measured along itself: letters on it neither open up nor collide.
function trail(line, away) {
    var spots = [], far = 0, step = 3, from = -0.05 * line.W
    for (var x = from; x <= 1.05 * line.W; x += step) {
        var slope = (line.y(x + 2) - line.y(x - 2)) / 4, n = 1 / Math.sqrt(1 + slope * slope), spot = {
            x: x + slope * n * away, y: line.y(x) - n * away, turn: Math.atan(slope) }
        if (spots.length) far += Math.sqrt(Math.pow(spot.x - spots[spots.length - 1].x, 2) + Math.pow(spot.y - spots[spots.length - 1].y, 2))
        spot.far = far
        spots.push(spot)
    }
    function between(i, share) {
        var a = spots[i], b = spots[i + 1]
        return { x: a.x + (b.x - a.x) * share, y: a.y + (b.y - a.y) * share, turn: a.turn + (b.turn - a.turn) * share, far: a.far + (b.far - a.far) * share }
    }
    return {
        reach: function(x) { for (var i = 0; i < spots.length - 1 && spots[i].x < x; i++); return spots[i].far },       // where the way itself is at x
        farAt: function(x) { var i = Math.max(0, Math.min(spots.length - 2, Math.floor((x - from) / step))); return between(i, (x - from) / step - i).far },
        at: function(far) {
            var low = 0, high = spots.length - 1
            while (high - low > 1) { var middle = (low + high) >> 1; if (spots[middle].far <= far) low = middle; else high = middle }
            return between(low, (far - spots[low].far) / (spots[low + 1].far - spots[low].far))
        }
    }
}

// Letters one by one on a trail; kerning is kept because the widths come from the whole words.
function bend(way, text, size, start, measure, color) {
    var letters = [], before = 0
    for (var i = 0; i < text.length; i++) {
        var after = measure(text.slice(0, i + 1), size), spot = way.at(start + (before + after) / 2)
        letters.push({ sign: text[i], x: spot.x, y: spot.y, turn: spot.turn, wide: after - before })
        before = after
    }
    return { letters: letters, size: size, color: color, from: start, to: start + before }
}

// Everything with its place. measure(text, size) = width. A buoy with a board marks the start of a good time, a crab in the sand its end;
// the current time stands in the water.
function layout(place, plan, line, measure) {
    var u = line.H / 1080, dot = { x: line.x(line.minute) }, out = { runs: [], dot: dot, line: line, mark: null, conches: [], crabs: [], buoys: [] }
    var found = Rules.beaches(place, line.first, line.last)
    out.beaches = found.map(function(b) { return [line.x(b[0]), line.x(b[1])] })
    dot.y = line.y(dot.x)
    var seen = found.some(function(b) { return hours(place, b, line, out, measure, u) && plan.beach && b[0] === plan.beach[0] })
    if (plan.beach && !seen) far(place, plan.beach, line, out, measure, u)
    if (plan.beach && plan.travel) {
        var way = trail(line, 170 * u), spot = way.at(way.farAt(line.x(plan.leave)))
        if (line.minute < plan.leave && spot.x > dot.x && spot.x < line.W * 0.93) out.mark = spot      // a quiet hint when to leave
    }
    out.time = clockSpot(Rules.clock(place, Math.floor(line.minute)), line, dot, u)
    found.forEach(function(b) { var drum = buoy(place, b, line, out.time, u); if (drum) out.buoys.push(drum) })
    return out
}

// One good time: a conch lies at its start, a crab with the time at its end. Answers whether both its times can be read.
function hours(place, beach, line, out, measure, u) {
    var size = 50 * u, left = line.W * 0.055, right = line.W * 0.945, x0 = line.x(beach[0]), x1 = line.x(beach[1]), text = Rules.clock(place, beach[1])
    if (x0 > right - 0.5 * BUOY * u) return false                          // so far to the right that the buoy has no place yet
    var shore = trail(line, 40 * u), sand = trail(line, 88 * u), low = trail(line, 112 * u), wide = measure(text, size)
    var crab = Math.max(sand.farAt(x1), sand.farAt(x0) + 0.9 * CRAB * u), tail = low.reach(sand.at(crab).x), end = tail - 0.60 * CRAB * u - wide
    if (x0 > -CONCH * u) out.conches.push(shore.at(shore.farAt(x0)))
    if (x1 > -CRAB * u && x1 < line.W + CRAB * u) out.crabs.push(sand.at(crab))
    // The time stands to the left of the crab; where there is no room for that, to its right.
    if (end < Math.max(low.reach(left), low.farAt(x0) + 0.7 * CONCH * u)) end = tail + 0.60 * CRAB * u
    if (x1 > left) out.runs.push(bend(low, text, size, Math.min(end, low.reach(right) - wide), measure, LIGHT))
    return true
}

// The buoy floats in the water just off the foam at the start of a good time. It never covers the current time: near it, it stays to the right.
// It goes when the good time has begun. Answer: its middle, the words on its board and how much of it is there.
function buoy(place, beach, line, time, u) {
    var x0 = line.x(beach[0]), wide = BUOY * u, there = Math.min(1, 1 - (line.minute - beach[0]) / 6)
    if (there <= 0 || x0 > line.W * 0.945 - 0.5 * wide) return null
    var x = Math.max(x0, time.x + time.wide + time.unit * 0.12 + 0.5 * wide), top = -1e9
    for (var p = x - 0.2 * wide; p <= x + 0.2 * wide; p += 8 * u) top = Math.max(top, line.y(p))
    return { x: x, y: Math.min(top + 0.47 * wide, 1040 * u - 0.27 * wide), there: there, title: "Beach Time", text: Rules.clock(place, beach[0]) }
}

// The next good time lies beyond the picture: its hours stand small at the far right, with the day if it is not today.
function far(place, beach, line, out, measure, u) {
    var size = 42 * u, way = trail(line, 104 * u), day = Rules.day(place, beach[0], line.minute)
    var text = (day ? day.charAt(0).toUpperCase() + day.slice(1) + " " : "") + Rules.clock(place, beach[0]) + " to " + Rules.clock(place, beach[1])
    out.runs.push(bend(way, text, size, way.reach(line.W * 0.945) - measure(text, size), measure, CALM))
}

// The time stands upright in the water under the dot, clear of the foam.
function clockSpot(text, line, dot, u) {
    var digits = text.split(" ")[0], unit = 184 * u, wide = 0, best = null
    for (var i = 0; i < digits.length; i++) wide += unit * (digits[i] === ":" ? 0.21 : 0.42)
    var box = { digits: digits, half: text.split(" ")[1].toLowerCase(), unit: unit, wide: wide + unit * 0.42, high: unit * 0.56 }
    for (var x = line.W * 0.05 + 16 * u; x <= dot.x - 20 * u; x += 4 * u) {
        var edge = -1e9
        for (var p = x; p <= x + box.wide; p += 6 * u) edge = Math.max(edge, line.y(p))
        var cost = edge + Math.abs(x - dot.x + 50 * u) * 0.35
        if (!best || cost < best.cost) best = { cost: cost, x: x, y: edge + 46 * u }
    }
    box.x = best.x; box.y = best.y
    return box
}

// Draws one of the two sheets: the "sand" with the times of the beach, or the "water" with the current time. picture(name) gives something drawImage takes, or
// null.
// bare: draw the line too, where there is no living beach whose foam is the line.
function paint(ctx, scene, picture, letters, part, bare) {
    var line = scene.line, u = line.H / 1080, wide = 3.2 * u
    ctx.lineJoin = "round"; ctx.textAlign = "center"; ctx.textBaseline = "alphabetic"
    function stroke(from, to, color, strength) {
        ;[[4, 0.08], [2.2, 0.16], [1, 1]].forEach(function(layer) {
            ctx.beginPath()
            for (var x = from; ; x = Math.min(to, x + 4)) { ctx.lineTo(x, line.y(x)); if (x >= to) break }
            ctx.strokeStyle = color; ctx.lineWidth = wide * layer[0]; ctx.globalAlpha = strength * layer[1]; ctx.stroke()
        })
    }
    if (part === "sand") {
        if (scene.mark) footprint(ctx, scene.mark, u)
        scene.runs.forEach(function(run) { write(ctx, run, letters) })
        return
    }
    if (bare) {
        stroke(-0.05 * line.W, 1.05 * line.W, BLUE, 0.5)
        ctx.font = Math.round(50 * u) + "px '" + letters + "'"; ctx.fillStyle = LIGHT; ctx.globalAlpha = 1
        scene.buoys.forEach(function(b) { ctx.fillText(b.text, b.x, b.y) })
        scene.beaches.forEach(function(b) { if (b[1] > 0) stroke(Math.max(0, b[0]), Math.min(1.05 * line.W, b[1]), SAND, 1) })
    }
    // Now: a small light in the foam.
    var glow = ctx.createRadialGradient(scene.dot.x, scene.dot.y, 0, scene.dot.x, scene.dot.y, 46 * u)
    glow.addColorStop(0, "rgba(235,247,255,1)"); glow.addColorStop(0.16, "rgba(190,225,255,0.95)"); glow.addColorStop(0.32, "rgba(70,150,255,0.45)")
    glow.addColorStop(1, "rgba(40,110,255,0)")
    ctx.globalAlpha = 1; ctx.fillStyle = glow; ctx.fillRect(scene.dot.x - 46 * u, scene.dot.y - 46 * u, 92 * u, 92 * u)
    figures(ctx, scene.time, picture)
    ctx.globalAlpha = 1
}

function write(ctx, run, letters) {
    ctx.font = Math.round(run.size) + "px '" + letters + "'"
    ;["shade", "letter"].forEach(function(layer) {
        run.letters.forEach(function(l) {
            if (l.sign === " ") return
            ctx.save()
            ctx.translate(l.x, l.y); ctx.rotate(l.turn)
            if (layer === "letter") { ctx.globalAlpha = 1; ctx.fillStyle = run.color; ctx.fillText(l.sign, 0, run.size * 0.36) }
            else {
                ctx.strokeStyle = "#000"; ctx.globalAlpha = 0.09
                ;[0.40, 0.27, 0.14].forEach(function(w) { ctx.lineWidth = run.size * w; ctx.strokeText(l.sign, 0, run.size * 0.36) })
            }
            ctx.restore()
        })
    })
}

// Where to leave: two small footprints in the sand.
function footprint(ctx, mark, u) {
    ctx.save()
    ctx.translate(mark.x, mark.y); ctx.rotate(mark.turn)
    ctx.fillStyle = "#ffe0b0"; ctx.globalAlpha = 1
    ;[[-9, -9], [9, 7]].forEach(function(foot) {
        ;[[4, 0, 7, 4.6], [-7, 0, 4.4, 3.6]].forEach(function(part) {
            ctx.save()
            ctx.translate((foot[0] + part[0]) * u, (foot[1] + part[1]) * u); ctx.scale(part[2] * u, part[3] * u)
            ctx.beginPath(); ctx.arc(0, 0, 1, 0, 2 * Math.PI); ctx.fill()
            ctx.restore()
        })
    })
    ctx.restore()
}

// The time in the glass figures of looks/tubes/small.
function figures(ctx, box, picture) {
    var x = box.x, unit = box.unit, middle = box.y + box.high / 2
    function hang(name, center, wide, high, down) {
        var p = picture(name)
        if (p) ctx.drawImage(p, center - wide * unit / 2, middle + down * unit - high * unit / 2, wide * unit, high * unit)
    }
    ctx.globalAlpha = 1
    for (var i = 0; i < box.digits.length; i++) {
        var wide = unit * (box.digits[i] === ":" ? 0.21 : 0.42)
        hang("digit-" + (box.digits[i] === ":" ? "colon" : box.digits[i]), x + wide / 2, 0.84, 0.96, 0)
        x += wide
    }
    ctx.globalAlpha = 0.8
    hang(box.half, x + unit * 0.22, 0.72, 0.48, 0.13)
}

// The buoy with the words on its board, in a square of its own: size wide, the picture on it.
function paintBuoy(ctx, drum, size, picture, letters) {
    var glow = ctx.createRadialGradient(0, 0, 0, 0, 0, 0.5 * size)
    ctx.save()
    ctx.translate(0.5 * size, 0.70 * size); ctx.scale(1, 0.34)              // its light in the water
    glow.addColorStop(0, "rgba(40,140,255,0.55)"); glow.addColorStop(0.6, "rgba(30,110,255,0.28)"); glow.addColorStop(1, "rgba(20,90,255,0)")
    ctx.fillStyle = glow; ctx.fillRect(-0.5 * size, -0.5 * size, size, size)
    ctx.restore()
    ctx.globalAlpha = 1
    ctx.drawImage(picture, 0, 0, size, size)
    ctx.textAlign = "center"; ctx.textBaseline = "alphabetic"; ctx.globalAlpha = 0.88
    ;[[drum.title, 0.098, 0.274, "#8e2418"], [drum.text, 0.155, 0.436, "#14305c"]].forEach(function(row) {
        ctx.font = "bold " + Math.round(row[1] * size) + "px '" + letters + "'"
        ctx.fillStyle = row[3]; ctx.fillText(row[0], 0.5 * size, row[2] * size)
    })
    ctx.globalAlpha = 1
}
