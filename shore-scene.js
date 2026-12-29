// What stands on the beach picture and where: the waterline, the time at the dot, one sentence bent along the line, the good time on the sand.
// Plain JavaScript that draws on a 2D canvas, so the lock screen (Qt) and a web page share it. Lengths in pixels of the screen.
.pragma library
.import "tide-rules.js" as Rules

var BACK = 0.12, FRONT = 0.11       // free part of the width before now and after the good time
var LEAST = 180, MOST = 660         // minutes on the screen
var SAND = "#f0b878", BLUE = "#3d8bf0"

// What to say now. travel: minutes to the beach. words: from the long form to the short one.
function plan(place, minute, travel) {
    var beach = Rules.nextBeach(place, minute), running = Rules.beaches(place, minute, minute + 1).filter(function(b) { return b[0] <= minute })[0] || null
    if (!beach) return { beach: null, running: running, leave: 0, state: "none", words: [], span: 480 }
    var leave = beach[0] - travel, span = Math.max(LEAST, Math.min(MOST, (beach[1] - minute) / (1 - BACK - FRONT))), day = Rules.day(place, beach[0], minute)
    var state = minute < leave ? "before" : "now", left = leave - minute
    var long = Rules.span(left), short = long.replace(/ hours?/, " h").replace(/ minutes?/, " min").replace(" and", ""), words
    if (state === "before" && day && beach[0] - minute > span * (1 - BACK)) {
        state = "far"
        words = ["Best beach time " + day + " at " + Rules.clock(place, beach[0]), "Beach " + day + " at " + Rules.clock(place, beach[0])]
    } else if (state === "before") words = [(travel ? "Leave in " : "Beach in ") + long, (travel ? "Leave in " : "Beach in ") + short]
    else words = [travel ? "Leave now" : "Best time now"]
    return { beach: beach, running: running, leave: leave, state: state, words: words, span: span }
}

// The waterline. minute may have a fraction; W, H = the screen.
function line(place, minute, span, W, H) {
    var first = minute - BACK * span, level = Rules.levels(place, first - 600), top = 0.17 * H, bottom = 0.79 * H
    var x = function(m) { return (m - first) / span * W }
    var y = function(px) { var share = level(first + px / W * span); return share < 0 ? (top + bottom) / 2 : bottom - (bottom - top) * share }
    return { x: x, y: y, W: W, H: H, minute: minute }
}

// A way beside the line at a constant distance, measured along itself: letters on it neither open up nor collide.
function trail(line, away) {
    var spots = [], far = 0, step = 3, from = -0.05 * line.W
    for (var x = from; x <= 1.05 * line.W; x += step) {
        var slope = (line.y(x + 2) - line.y(x - 2)) / 4, n = 1 / Math.sqrt(1 + slope * slope), spot = { x: x + slope * n * away, y: line.y(x) - n * away, turn: Math.atan(slope) }
        if (spots.length) far += Math.sqrt(Math.pow(spot.x - spots[spots.length - 1].x, 2) + Math.pow(spot.y - spots[spots.length - 1].y, 2))
        spot.far = far
        spots.push(spot)
    }
    function between(i, share) {
        var a = spots[i], b = spots[i + 1]
        return { x: a.x + (b.x - a.x) * share, y: a.y + (b.y - a.y) * share, turn: a.turn + (b.turn - a.turn) * share, far: a.far + (b.far - a.far) * share }
    }
    return {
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

// Everything with its place. measure(text, size) = width. side: where the time stood last, "above" or "below".
// The time always stands in full; when room is short, the sentence gets smaller first.
function layout(place, plan, line, measure, side) {
    var out, caps = [[1, 132], [1, 104], [1, 80], [0.88, 80], [0.76, 62], [0.6, 48]]
    for (var i = 0; i < caps.length; i++) {
        out = attempt(place, plan, line, measure, side, caps[i][0], caps[i][1])
        if (out.time.fits) break
    }
    return out
}

function attempt(place, plan, line, measure, side, clockSize, cap) {
    var u = line.H / 1080, gap = 40 * u, dot = { x: line.x(line.minute) }, out = { runs: [], dot: dot, line: line, beach: null, running: null, mark: null }
    var right = line.W * 0.95 - 20 * u, on = function(away, size) { return trail(line, away + 0.36 * size) }
    dot.y = line.y(dot.x)
    if (plan.beach) out.beach = [line.x(plan.beach[0]), line.x(plan.beach[1])]
    if (plan.running) out.running = [line.x(plan.running[0]), line.x(plan.running[1])]
    var tier = plan.words.length ? sentence(plan, line, out, measure, u, gap, right, on, cap * u) : gap
    if (plan.beach && out.beach[0] < right - 60 * u) goodTime(place, plan, out, measure, u, tier, right, on)
    out.time = clockSpot(Rules.clock(place, Math.floor(line.minute)), line, out, u, side, clockSize)
    return out
}

// The sentence, as large as its piece of the line carries; the long form unless a shorter one gets clearly larger.
function sentence(plan, line, out, measure, u, gap, right, on, big) {
    var waits = plan.state === "before", mark = line.x(plan.leave), way = on(gap, big), best = null
    if (waits && plan.leave < plan.beach[0]) out.mark = { x: mark, y: line.y(mark), turn: Math.atan((line.y(mark + 2) - line.y(mark - 2)) / 4) }
    var from = way.farAt(out.dot.x) + 62 * u, to = way.farAt(waits ? Math.min(mark, right) : right) - 26 * u
    plan.words.forEach(function(text) {
        var size = Math.min(big, big * (to - from) / measure(text, big))
        if (!best || size > best.size * 1.2) best = { text: text, size: size }
    })
    var short = best.size < 72 * u                  // too short a way: the words run on over the mark and the sand
    if (short) {
        best = { text: plan.words[plan.words.length - 1] }
        best.size = Math.min(big, 104 * u, big * (way.farAt(right) - from) / measure(best.text, big))
    }
    var room = short || !(waits || plan.state === "far") ? 0 : to - from - measure(best.text, best.size)
    out.runs.push(bend(on(gap, best.size), best.text, best.size, from + room / 2, measure, SAND))
    return short || !waits ? gap + best.size * 1.15 : gap
}

// Start and end of the good time on the warm sand.
function goodTime(place, plan, out, measure, u, tier, right, on) {
    var line0 = out.dot.x + 40 * u, size = 46 * u, way = on(tier, size), a = Rules.clock(place, plan.beach[0]), b = Rules.clock(place, plan.beach[1])
    var from = way.farAt(Math.max(out.beach[0], line0)) + 12 * u, to = way.farAt(Math.min(out.beach[1], right)), wa = measure(a, size), wb = measure(b, size)
    var whole = out.beach[1] <= right + 1, add = function(way, text, at) { out.runs.push(bend(way, text, size, at, measure, SAND)) }
    if (out.beach[0] < line0) {                     // it has begun: only its end is news
        if (whole) add(way, "until " + b, Math.max(from, to - measure("until " + b, size)))
        return
    }
    if (!whole) { if (from + wa < to) add(way, a, from); return }
    if (wa + wb + 40 * u > to - from) {             // a short good time: one line for both
        var both = a + " to " + b, wide = measure(both, size)
        add(way, both, Math.max(way.farAt(line0), Math.min(way.farAt(right) - wide, (from + to - wide) / 2)))
    } else { add(way, a, from); add(way, b, to - wb) }
}

// The time stands upright beside the dot, where it is nearest to it without touching the line or the words.
function clockSpot(text, line, out, u, side, size) {
    var digits = text.split(" ")[0], unit = 400 * u * size, wide = 0, best = null, i, x
    for (i = 0; i < digits.length; i++) wide += unit * (digits[i] === ":" ? 0.21 : 0.42)
    var box = { digits: digits, half: text.split(" ")[1].toLowerCase(), unit: unit, wide: wide + unit * 0.34, high: unit * 0.56 }
    var swell = 20 * u, left = line.W * 0.05 + swell - unit * 0.05, top = line.H * 0.05 + swell, bottom = line.H * 0.95 - swell, free = 30 * u
    ;["above", "below"].forEach(function(way) {
        for (x = left; x <= out.dot.x + 60 * u; x += 6 * u) {
            var edge = way === "above" ? 1e9 : -1e9, spot, dx
            for (var p = x - free; p <= x + box.wide + free; p += 8 * u) edge = way === "above" ? Math.min(edge, line.y(p)) : Math.max(edge, line.y(p))
            out.runs.forEach(function(run) { run.letters.forEach(function(l) {
                if (way === "above" && l.x > x - free && l.x < x + box.wide + free) edge = Math.min(edge, l.y - run.size * 0.45)
            }) })
            spot = way === "above" ? edge - free - box.high : edge + free * 1.3
            if (spot < top || spot + box.high > bottom) continue
            dx = Math.max(0, x - out.dot.x, out.dot.x - x - box.wide)
            var dy = way === "above" ? out.dot.y - spot - box.high : spot - out.dot.y, cost = Math.sqrt(dx * dx + dy * dy) + Math.abs(x - out.dot.x) * 0.05 - (way === side ? 60 * u : 0) - (way === "above" ? 40 * u : 0)
            if (!best || cost < best.cost) best = { cost: cost, x: x, y: spot, side: way }
        }
    })
    box.fits = best !== null
    box.x = best ? best.x : left; box.y = best ? best.y : top; box.side = best ? best.side : "above"
    return box
}

// Draws it all. picture(name) gives something drawImage takes, or null. words: strength of the letters, 0 to 1.
// bare: draw the line too, where there is no living beach whose foam is the line.
function paint(ctx, scene, picture, letters, words, bare) {
    var line = scene.line, u = line.H / 1080, wide = 3.2 * u
    ctx.lineJoin = "round"; ctx.textAlign = "center"; ctx.textBaseline = "alphabetic"
    function stroke(from, to, color, strength) {
        ;[[4, 0.08], [2.2, 0.16], [1, 1]].forEach(function(layer) {
            ctx.beginPath()
            for (var x = from; ; x = Math.min(to, x + 4)) { ctx.lineTo(x, line.y(x)); if (x >= to) break }
            ctx.strokeStyle = color; ctx.lineWidth = wide * layer[0]; ctx.globalAlpha = strength * layer[1]; ctx.stroke()
        })
    }
    if (bare) {
        stroke(-0.05 * line.W, 1.05 * line.W, BLUE, 0.5)
        if (scene.beach && scene.beach[1] > scene.dot.x) stroke(Math.max(scene.dot.x, scene.beach[0]), Math.min(1.05 * line.W, scene.beach[1]), SAND, 0.75 * words)
    }
    if (scene.time.side === "above") shade(ctx, scene.time)
    if (scene.mark) footprint(ctx, scene.mark, u, words)
    scene.runs.forEach(function(run) { write(ctx, run, letters, words) })
    // Now: a small light in the foam.
    var glow = ctx.createRadialGradient(scene.dot.x, scene.dot.y, 0, scene.dot.x, scene.dot.y, 46 * u)
    glow.addColorStop(0, "rgba(235,247,255,1)"); glow.addColorStop(0.16, "rgba(190,225,255,0.95)"); glow.addColorStop(0.32, "rgba(70,150,255,0.45)")
    glow.addColorStop(1, "rgba(40,110,255,0)")
    ctx.globalAlpha = 1; ctx.fillStyle = glow; ctx.fillRect(scene.dot.x - 46 * u, scene.dot.y - 46 * u, 92 * u, 92 * u)
    figures(ctx, scene.time, picture)
    ctx.globalAlpha = 1
}

function write(ctx, run, letters, strength) {
    ctx.font = Math.round(run.size) + "px '" + letters + "'"
    ;["shade", "letter"].forEach(function(layer) {
        run.letters.forEach(function(l) {
            if (l.sign === " ") return
            ctx.save()
            ctx.translate(l.x, l.y); ctx.rotate(l.turn)
            if (layer === "letter") { ctx.globalAlpha = strength; ctx.fillStyle = run.color; ctx.fillText(l.sign, 0, run.size * 0.36) }
            else {
                ctx.strokeStyle = "#000"; ctx.globalAlpha = 0.16 * strength
                ;[0.34, 0.22, 0.12].forEach(function(w) { ctx.lineWidth = run.size * w; ctx.strokeText(l.sign, 0, run.size * 0.36) })
            }
            ctx.restore()
        })
    })
}

// Darker sand behind the time.
function shade(ctx, box) {
    ctx.save()
    ctx.translate(box.x + box.wide / 2, box.y + box.high / 2); ctx.scale(box.wide * 0.66, box.high * 1.0)
    var soft = ctx.createRadialGradient(0, 0, 0, 0, 0, 1)
    soft.addColorStop(0, "rgba(0,2,10,0.55)"); soft.addColorStop(0.5, "rgba(0,2,10,0.42)"); soft.addColorStop(1, "rgba(0,2,10,0)")
    ctx.globalAlpha = 1; ctx.fillStyle = soft; ctx.fillRect(-1, -1, 2, 2)
    ctx.restore()
}

// Where to leave: two small footprints on the line.
function footprint(ctx, mark, u, strength) {
    ctx.save()
    ctx.translate(mark.x, mark.y); ctx.rotate(mark.turn)
    ctx.fillStyle = "#ffe0b0"; ctx.globalAlpha = strength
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
    hang(box.half, x + unit * 0.20, 0.6, 0.4, 0.16)
}
