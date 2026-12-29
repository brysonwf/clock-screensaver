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
uniform highp vec2 running;     // the same of a good time that is just ending
uniform highp vec3 beach;       // start and end of the good time; how strong it shines
uniform highp vec2 wash;        // where the waves are on their way up and back; how strong they are

float line(float n) {            // read at the middle of a dot, as chips round what lies between two dots
    vec4 v = texture2D(curveTop, vec2((n + 0.5) / 1024.0, 0.5));
    return (v.r + v.g / 255.0) * size.y;
}
float within(vec2 ends, float x) { return smoothstep(ends.x - 0.22, ends.x + 0.28, x) * (1.0 - smoothstep(ends.y - 0.28, ends.y + 0.22, x)); }

void main() {
    vec2 p = qt_TexCoord0 * size;
    float along = p.x + pan;
    // How far below the waterline, straight across it: above 0 lies water, below 0 sand.
    float rowx = p.x - lift.x, dots = rowx / size.x * 1024.0 - 0.5, dot0 = floor(dots), y0 = line(dot0), y1 = line(dot0 + 1.0), slope = (y1 - y0) * 1024.0 / size.x;
    float d = (p.y - lift.y - mix(y0, y1, dots - dot0)) / sqrt(1.0 + slope * slope);

    // The wash: every stretch of the beach has its own moment.
    float slow = texture2D(foam, vec2(along * 0.23, change.x)).g, phase = wash.x + (slow - 0.5) * 4.5;
    phase += 0.35 * sin(phase);
    float run = wash.y * (0.5 - 0.5 * cos(phase)), speed = max(0.0, sin(phase)) * wash.y;
    float uneven = (texture2D(foam, vec2(along * 0.62, 0.37)).g - 0.5) * 0.03, highest = uneven - 0.055 * wash.y, s = d - uneven + 0.075 * run - 0.02;
    vec4 bits = texture2D(foam, vec2(along * 1.1, p.y * 1.1)), fine = texture2D(foam, vec2(along * 2.3 + 0.3, p.y * 2.3 - 0.06 * run));

    // Sand under the moon, warm and clear at the good time; dunes along the upper edge.
    vec3 land = texture2D(sandy, vec2(along, p.y) / 1.6).rgb;
    vec4 upper = texture2D(dunes, vec2(along / 12.8 + 0.575, min(p.y / 1.28, 0.998)));
    land = mix(land, upper.rgb / max(upper.a, 0.01) * 1.55, upper.a * step(p.y, 1.28));
    float gray = dot(land, vec3(0.35, 0.5, 0.15));
    float good = max(within(beach.xy, rowx) * beach.z, within(running, rowx));
    float warm = good * smoothstep(0.25, 0.75, p.y) * exp(min(0.0, d + 0.25) * 1.6);
    vec3 night = mix(vec3(gray), land, 0.42) * vec3(0.250, 0.310, 0.450) * (0.75 + 0.45 * smoothstep(-0.9, 0.0, d));
    vec3 color = mix(night, land * vec3(1.02, 0.86, 0.66), warm);
    float wet = smoothstep(highest - 0.02, highest + 0.015, d);
    color *= mix(1.0, 0.50, wet);
    float left = 1.0 - smoothstep(0.0, 0.012, abs(d - highest));      // the line the last wave left
    color += vec3(0.30, 0.38, 0.48) * left * fine.r * 0.35;

    // Water: thin over the sand, then deep; two layers slide past each other.
    vec2 q = vec2(along, p.y) / 1.6;
    vec3 water = texture2D(ocean, q + flow.xy).rgb * 0.6 + texture2D(ocean, q * 1.37 + vec2(0.4, 0.0) + flow.zw).rgb * 0.6;
    water = water * vec3(0.55, 0.80, 1.05) * exp(-max(0.0, d) * 0.9);
    vec3 blue = vec3(0.08, 0.46, 1.0);
    float swell = pow(0.5 + 0.5 * sin(along * 2.1 - change.y * 6.2831853 + p.y * 3.0 + bits.g * 5.0), 4.0);
    water += blue * bits.b * swell * exp(-max(0.0, d) * 1.6) * 0.95;  // plankton
    // The next wave comes in and lights up as it nears the sand.
    float way = fract(phase / 6.2831853), off = s - 0.62 * (1.0 - way) + (slow - 0.5) * 0.10 + (bits.g - 0.5) * 0.06;
    float crest = exp(-off * off * 1400.0) + 0.35 * exp(-abs(off) * 14.0) * step(0.0, off);
    water += (blue * 0.55 + vec3(0.10, 0.12, 0.14) * fine.r) * crest * way * way * (0.35 + 0.65 * bits.r + 0.3 * fine.g);
    color = mix(color, mix(color * vec3(0.55, 0.75, 1.0), water, smoothstep(0.0, 0.16, s)), smoothstep(-0.004, 0.006, s));

    // The breaking edge: a thin line of foam, lace behind it, and its own blue light while it runs up.
    float edge = exp(-abs(s - 0.008) * 95.0), trail = smoothstep(0.0, 0.03, s) * (1.0 - smoothstep(0.05, 0.24, s));
    color += vec3(0.50, 0.60, 0.70) * (edge * (0.35 + 0.65 * fine.r) + trail * (bits.r * 0.35 + fine.r * 0.25) * (0.35 + 0.65 * run));
    color += blue * (exp(-abs(s - 0.02) * 20.0) * (0.10 + 0.60 * speed) * (0.5 + 0.5 * bits.r));

    // Dimmer in the past, dark toward the edges of the screen.
    color *= 0.62 + 0.38 * smoothstep(here - 0.3, here + 0.3, rowx);
    color *= (1.0 - smoothstep(size.y - 0.45, size.y + 0.10, p.y)) * (0.45 + 0.55 * smoothstep(0.0, 0.6, p.x) * smoothstep(0.0, 0.6, size.x - p.x));
    gl_FragColor = vec4(color, 1.0) * qt_Opacity;
}
`
