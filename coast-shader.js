// The look of the beach from above: one small shader, used by the lock screen (Qt) and by a web page (WebGL) alike.
.pragma library

var source = `
// All lengths are in dials of the clock (0.42 of the screen's height). The landscape slides by, the curve and the times stay.
#ifdef GL_ES
precision highp float;
#endif
varying highp vec2 qt_TexCoord0;
uniform lowp float qt_Opacity;
uniform sampler2D curveTop;     // one row: where the waterline lies, 0 = upper edge, 1 = lower edge; red = coarse, green = fine
uniform sampler2D ocean;
uniform sampler2D sandy;
uniform sampler2D dunes;
uniform sampler2D foam;
uniform highp vec2 size;        // of this area
uniform highp float pan;        // how far the camera has gone along the beach
uniform highp vec4 flow;        // how far two layers of water have flowed
uniform highp vec2 change;      // the same for the shape of the waterline and the glow in the swell
uniform highp float here;       // where now is
uniform highp vec2 lift;        // where the swell has carried the waterline
uniform highp vec4 beach;       // start and end of two good times; an unused one lies far outside
uniform highp vec2 surge;       // the wave that carries the conch: where, and how strong
uniform highp vec3 wash;        // where three trains of waves are on their way up the sand and back

float line(float n) {            // read at the middle of a dot, as chips round what lies between two dots
    vec4 v = texture2D(curveTop, vec2((n + 0.5) / 1024.0, 0.5));
    return (v.r + v.g / 255.0) * size.y;
}
// The foam along the good time: how far it reaches into the water (dials, 0.01 = 4.5 pixels at 1080), how white it is, how white the foam elsewhere is.
const float FOAM_WIDE = 0.15, FOAM_LIGHT = 1.0, FOAM_ELSEWHERE = 0.55;
float between(vec2 ends, float x) { return smoothstep(ends.x - 0.06, ends.x + 0.08, x) * (1.0 - smoothstep(ends.y - 0.12, ends.y + 0.06, x)); }
float within(vec2 ends, float x) { return smoothstep(ends.x - 0.22, ends.x + 0.28, x) * (1.0 - smoothstep(ends.y - 0.28, ends.y + 0.22, x)); }

// One train of waves: a row of tongues, each with its own moment and strength. x = how far up it reaches, y = how fast it runs, z = its middle.
vec3 tongues(float x, float phase, float far, float round) {
    float n = floor(x), c = fract(x) - 0.5, own = fract(sin(mod(n, round) * 12.9898) * 437.585), arc = 1.0 - 4.0 * c * c;
    phase += own * 6.2831853;
    phase += 0.5 * sin(phase);
    return vec3(far * arc * (0.55 + 0.45 * own) * (0.5 - 0.5 * cos(phase)), sin(phase), arc);
}
float rim(float s, vec3 t) { return exp(-abs(s) * 70.0) * smoothstep(0.0, 0.35, t.z) * (0.45 + 0.55 * max(0.0, t.y)); }

float quick(float behind, vec3 t) { return max(0.0, t.y) * smoothstep(0.0, 0.35, t.z) * (1.0 - smoothstep(0.0, 0.03, behind)); }

void main() {
    vec2 p = qt_TexCoord0 * size, land2 = p / 1.5 + vec2(pan, 0.0);      // 1.5 = how near the camera is
    float along = land2.x;
    // How far below the waterline, straight across it: above 0 lies water, below 0 sand.
    float rowx = p.x - lift.x, dots = rowx / size.x * 1024.0 - 0.5, dot0 = floor(dots), y0 = line(dot0), y1 = line(dot0 + 1.0),
        slope = (y1 - y0) * 1024.0 / size.x;
    float d = (p.y - lift.y - mix(y0, y1, dots - dot0)) / sqrt(1.0 + slope * slope);

    // The wash: three trains of tongues over one calm shape.
    float slow = texture2D(foam, vec2(along * 0.15625, change.x)).g, bent = along + 0.8 * slow;
    vec3 t1 = tongues(bent * 0.9375, wash.x, 0.115, 6.0), t2 = tongues(bent * 1.71875 + 0.37, wash.y, 0.085, 11.0),
         t3 = tongues(bent * 0.625 + 0.71, wash.z, 0.12, 4.0);
    float base = d + 0.045 + (texture2D(foam, vec2(along * 0.625, 0.37)).g - 0.5) * 0.05 - 0.05;
    float s1 = base + t1.x, s2 = base + t2.x, s3 = base + t3.x,
        s4 = base + 0.12 * surge.y * exp(-(rowx - surge.x) * (rowx - surge.x) * 9.0), s = max(max(s1, s4), max(s2, s3)),
        highest = -0.115 * max(t1.z, t3.z) * 0.9;
    float run = max(t1.x, max(t2.x, t3.x)) * 8.0, speed = max(quick(s - s1, t1), max(quick(s - s2, t2), quick(s - s3, t3)));
    vec4 bits = texture2D(foam, land2 * 1.09375), fine = texture2D(foam, vec2(along * 2.34375 + 0.3, land2.y * 2.3 - 0.06 * run));

    // Sand under the moon, warm and clear at the good time; dunes along the upper edge.
    vec3 land = texture2D(sandy, land2 / 1.6).rgb;
    float up = land2.y / 1.28 + 0.368;       // which part of the strip of dunes is seen
    vec4 upper = texture2D(dunes, vec2(along / 6.4 + 0.42, min(up, 0.998)));
    land = mix(land, upper.rgb / max(upper.a, 0.01) * 1.55, upper.a * step(up, 1.0));
    float gray = dot(land, vec3(0.35, 0.5, 0.15));
    float good = max(within(beach.xy, rowx), within(beach.zw, rowx));
    float warm = good * smoothstep(0.25, 0.75, p.y) * exp(min(0.0, d + 0.25) * 1.6);
    vec3 night = mix(vec3(gray), land, 0.42) * vec3(0.250, 0.310, 0.450) * (0.75 + 0.45 * smoothstep(-0.9, 0.0, d));
    vec3 color = mix(night, land * vec3(1.02, 0.86, 0.66), warm);
    float wet = smoothstep(highest - 0.05, highest + 0.02, base);
    color *= mix(1.0, 0.50, wet);
    // Water: thin over the sand, then deep; two layers slide past each other.
    vec2 q = land2 / 1.6;
    vec3 water = texture2D(ocean, q + flow.xy).rgb * 0.6 + texture2D(ocean, q * 1.25 + vec2(0.4, 0.0) + flow.zw).rgb * 0.6;
    water = water * vec3(0.55, 0.80, 1.05) * exp(-max(0.0, d) * 0.9);
    vec3 blue = vec3(0.08, 0.46, 1.0);
    float swell = pow(0.5 + 0.5 * sin(along * 1.9635 - change.y * 6.2831853 + land2.y * 3.0 + bits.g * 5.0), 4.0);
    water += blue * bits.b * swell * exp(-max(0.0, d) * 1.6) * 0.95;  // plankton
    // The next wave comes in and lights up as it nears the sand.
    float way = fract(wash.x / 6.2831853 + slow * 0.8), off = s - 0.75 * (1.0 - way) + (slow - 0.5) * 0.10 + (bits.g - 0.5) * 0.06;
    float crest = exp(-off * off * 700.0) + 0.35 * exp(-abs(off) * 9.0) * step(0.0, off);
    water += (blue * 0.55 + vec3(0.10, 0.12, 0.14) * fine.r) * crest * way * way * (1.0 - smoothstep(0.86, 1.0, way)) * (0.35 + 0.65 * bits.r + 0.3 * fine.g);
    color = mix(color, mix(color * vec3(0.50, 0.72, 1.0) + vec3(0.0, 0.012, 0.035), water, smoothstep(0.0, 0.20, base)), smoothstep(-0.004, 0.006, s));

    // The breaking edge: a thin line of foam, lace behind it, and its own blue light while it runs up.
    float edge = rim(s1, t1) + rim(s2, t2) + rim(s3, t3), trail = smoothstep(0.0, 0.03, s) * (1.0 - smoothstep(0.10, 0.34, base));
    float live = max(between(beach.xy, rowx), between(beach.zw, rowx)), calm = mix(FOAM_ELSEWHERE, 1.0, live);
    color += vec3(0.44, 0.58, 0.74) * calm * (min(edge, 1.2) * (0.30 + 0.80 * fine.r) + trail * (bits.r * 0.42 + fine.r * 0.16)
        * (0.40 + 0.60 * min(run, 1.0)));
    color += blue * (exp(-abs(s - 0.02) * 16.0) * (0.12 + 0.55 * speed) * (0.5 + 0.5 * bits.r));

    // Along the good time the foam is thick, white and a little warm: bubbles close together at the edge, torn lace behind.
    float froth = smoothstep(-0.004, 0.012, s) * exp(-max(s, 0.0) / FOAM_WIDE) * live;
    float lumps = texture2D(foam, vec2(along * 3.90625 + 0.1, land2.y * 3.9 - 0.10 * run)).r;
    float thick = smoothstep(0.10, 0.85, bits.r * 0.75 + fine.r * 0.65 + lumps * 0.45 + 0.75 * exp(-max(s, 0.0) * 26.0) + 0.12 * run - 0.12);
    color = mix(color, vec3(1.0, 0.95, 0.86) * (0.70 + 0.25 * fine.r + 0.15 * lumps), min(froth * thick * 1.5 * FOAM_LIGHT, 0.96));
    color += vec3(0.22, 0.20, 0.17) * exp(-abs(s) * 14.0) * live;

    // Dimmer in the past, dark toward the edges of the screen.
    color *= 0.62 + 0.38 * smoothstep(here - 0.3, here + 0.3, rowx);
    color *= (1.0 - smoothstep(size.y - 0.45, size.y + 0.10, p.y)) * (0.45 + 0.55 * smoothstep(0.0, 0.6, p.x) * smoothstep(0.0, 0.6, size.x - p.x));
    gl_FragColor = vec4(color, 1.0) * qt_Opacity;
}
`
