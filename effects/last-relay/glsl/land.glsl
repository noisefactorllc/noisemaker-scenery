#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float approach;
uniform float altitude;
uniform float veil;
uniform float motes;
uniform float focus;
uniform float scan;
uniform float ion;
out vec4 fragColor;

float hashCell(vec2 p) {
    uint h = (uint(int(p.x)) * 1597334677u) ^ (uint(int(p.y)) * 3812015801u);
    h = (h ^ (h >> 16u)) * 2246822519u;
    h = (h ^ (h >> 13u)) * 3266489917u;
    return float(h ^ (h >> 16u)) * 2.32830643654e-10;
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (vec2(3.0) - 2.0 * f);
    return mix(mix(hashCell(i), hashCell(i + vec2(1.0, 0.0)), f.x),
               mix(hashCell(i + vec2(0.0, 1.0)), hashCell(i + vec2(1.0)), f.x), f.y);
}

float fbm(vec2 q) {
    vec2 p = q;
    float a = 0.5;
    float v = 0.0;
    for (int i = 0; i < 6; i++) {
        v += a * noise2(p);
        p = vec2(1.63 * p.x - 1.25 * p.y, 1.25 * p.x + 1.63 * p.y) + vec2(8.31, 3.17);
        a *= 0.5;
    }
    return v;
}

float sat(float x) { return clamp(x, 0.0, 1.0); }
float sq(float x) { return x * x; }

// Highland moor elevation, fractured basalt crags, moss hummocks and wide bog mirror pools.
// World domain: x in [-32, 32], z in [-6, 58] at 0.125 m/texel.
vec4 draw(vec2 pixel) {
    vec2 p = (pixel - vec2(256.0, 48.0)) * 0.125;

    float broad = fbm(p * 0.072 + vec2(4.2, -1.9));
    float mid = fbm(p * 0.24 + vec2(-3.1, 7.4));
    float tussock = fbm(p * 0.92 + vec2(11.3, 2.7));
    float ridgeN = 1.0 - abs(fbm(p * 0.48 + vec2(2.6, -5.8)) - 0.5) * 2.0;
    float crag = sq(sat(ridgeN));

    // Rolling highland valley rising into mossy hills toward the distant dishes.
    float distRise = smoothstep(12.0, 48.0, p.y) * (2.15 + 1.65 * broad);
    float flankRise = smoothstep(5.5, 22.0, abs(p.x + 0.6 * sin(p.y * 0.12))) * (1.25 + 0.85 * broad);

    // Wide organic foreground bog pool (water level y = 0.0) reflecting hero dish, beacons & lightning.
    float poolCenter = 0.35 + 1.35 * sin(p.y * 0.26 - 0.5) + 0.45 * cos(p.y * 0.57);
    float poolDist = length(vec2((p.x - poolCenter) * 0.27, (p.y - 8.2) * 0.125));
    float basin = 1.0 - smoothstep(0.62, 1.38, poolDist + 0.38 * (mid - 0.5));

    // Dramatic rocky basalt-and-moss banks framing bottom-left and bottom-right corners.
    float leftBank = exp(-sq(length((p - vec2(-4.4, 5.4)) * vec2(0.34, 0.25)))) * 0.82;
    float rightBank = exp(-sq(length((p - vec2(5.4, 6.2)) * vec2(0.28, 0.22)))) * 1.08;
    float heroMound = exp(-sq(length((p - vec2(-5.4, 13.0)) * vec2(0.22, 0.22)))) * 0.68;
    float rightDishKnoll = exp(-sq(length((p - vec2(6.6, 19.6)) * vec2(0.18, 0.18)))) * 0.85;

    float h = 0.14 + distRise + flankRise + leftBank + rightBank + heroMound + rightDishKnoll;
    h += (mid - 0.48) * 0.58 + (tussock - 0.5) * 0.24;

    // Carve broad bog basin below y = 0.0, keeping organic mossy islands and shore peninsulas.
    float islet = smoothstep(0.64, 0.84, tussock) * 0.26;
    h -= basin * (0.56 - islet);

    // Keep the immediate camera corridor safely graded near low bog shore.
    float camClear = exp(-sq(length((p - vec2(-0.2, -0.4)) * vec2(0.26, 0.24))));
    h = mix(h, 0.10 + 0.09 * tussock, camClear * 0.58);

    // Fractured wet basalt rock ledges along foreground corners and steeper ridges.
    float rockZone = smoothstep(0.30, 0.72, crag * 0.72 + rightBank * 0.85 + leftBank * 0.65 + smoothstep(0.65, 2.4, h) * 0.30);
    float rockLift = rockZone * smoothstep(0.42, 0.84, crag * 0.6 + tussock * 0.4) * 0.38;
    h += rockLift;

    float rockMask = sat(rockZone * smoothstep(0.32, 0.68, crag * 0.55 + tussock * 0.55));
    float mossMask = sat(smoothstep(-0.02, 0.26, h) * (0.62 + 0.62 * mid - 0.76 * rockMask));
    float wetMask = sat(1.0 - smoothstep(-0.04, 0.36, h));

    return vec4(h, rockMask, mossMask, wetMask);
}

void main() { fragColor = draw(gl_FragCoord.xy); }
