#version 300 es
// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

precision highp float;
precision highp int;
uniform vec2 resolution;
uniform float time;
uniform float travel;
uniform float drift;
uniform float altitude;
uniform float alpenglow;
uniform float snow;
uniform float clarity;
uniform float ripples;
uniform float mist;
out vec4 fragColor;

const float TAU = 6.28318530718;

float sq(float x) { return x * x; }

float hash21(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += vec3(dot(p3, p3.yzx + vec3(33.33)));
    return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (vec2(3.0) - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
               mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Sharp ridged multifractal noise for craggy glaciated granite horns, vertical headwalls, and aretes.
float cirqueRidge(vec2 q) {
    vec2 p = q;
    float s = 0.0;
    float a = 0.52;
    float w = 1.0;
    for (int i = 0; i < 4; i++) {
        float n = 1.0 - abs(2.0 * noise2(p) - 1.0);
        n = n * n * w;
        w = clamp(n * 1.78, 0.20, 1.0);
        s += a * n;
        p = vec2(1.64 * p.x - 1.20 * p.y, 1.20 * p.x + 1.64 * p.y) + vec2(9.7, -6.3);
        a *= 0.49;
    }
    return s;
}

// Curved U-shaped far tarn shoreline distance (closest along flanking walls, deepest in central scree cove).
float cirqueShoreZ(float x) {
    return 74.0 - 0.0080 * x * x;
}

// 3D world-space U-shaped alpine granite cirque elevation (y = 0 at tarn waterline, dist ~ 30..146).
// Sculpted with sharp jagged granite peaks, recessed concave upper glacier shelves, sheer vertical
// headwall buttresses below the glaciers, and sweeping central + right talus aprons.
float cirqueHeight(vec2 xz) {
    float x = xz.x;
    float z = xz.y;
    float shoreZ = cirqueShoreZ(x);
    float back = z - shoreZ;
    if (back < -8.0) { return -2.0; }

    // Amphitheater base: smooth talus ramp rising cleanly from shoreline into steep headwalls.
    float talusFoot = smoothstep(-2.0, 22.0, back) * 7.8;
    float headwallStep = smoothstep(14.0, 34.0, back) * 9.2;
    float upperBowl = smoothstep(32.0, 56.0, back) * 7.2;
    float bowlBase = talusFoot + headwallStep + upperBowl;

    // Flanking steep alpine valley walls hugging left and right borders.
    float leftWall = smoothstep(34.0, 82.0, -x) * smoothstep(-4.0, 34.0, back) * 20.5;
    float rightWall = smoothstep(30.0, 80.0, x) * smoothstep(-5.0, 32.0, back) * 29.5;

    // Left glaciated massif: jagged outer twin peaks + steep inner horn above a recessed glacier bowl.
    vec2 pL1 = vec2((x + 56.0) / 17.5, (z - 94.0) / 16.5);
    float mL1 = 13.0 * exp(-pow(dot(pL1, pL1) + 0.001, 0.66));
    vec2 pL2 = vec2((x + 38.0) / 14.5, (z - 102.0) / 15.0);
    float mL2 = 17.4 * exp(-pow(dot(pL2, pL2) + 0.001, 0.62));
    vec2 pL3 = vec2((x + 25.0) / 12.0, (z - 96.0) / 13.5);
    float mL3 = 16.0 * exp(-pow(dot(pL3, pL3) + 0.001, 0.64));

    // Recessed central sentinel pyramid tooth framed between dramatic glacial U-cols.
    vec2 pMid = vec2((x + 6.5) / 11.8, (z - 115.0) / 14.0);
    float mMid = 15.6 * exp(-pow(dot(pMid, pMid) + 0.001, 0.62));
    vec2 pMidSub = vec2((x + 12.0) / 7.5, (z - 112.0) / 10.5);
    float mMidSub = 11.2 * exp(-pow(dot(pMidSub, pMidSub) + 0.001, 0.66));

    // Glacial saddle cols + hanging center glacier chute carved cleanly around the central tooth.
    float colCut = 7.8 * exp(-sq((x - 4.0) / 14.0) - sq((z - 102.0) / 21.0))
                 + 6.4 * exp(-sq((x + 17.5) / 10.5) - sq((z - 104.0) / 19.0))
                 + 4.2 * exp(-sq((x + 6.5) / 9.0) - sq((z - 93.0) / 13.0));

    // Dominant serrated sunlit right alpine ridge soaring cleanly toward top-right corner.
    vec2 pR1 = vec2((x - 20.5) / 14.5, (z - 101.0) / 16.0);
    float mR1 = 19.8 * exp(-pow(dot(pR1, pR1) + 0.001, 0.63));
    vec2 pR2 = vec2((x - 41.5) / 18.0, (z - 92.0) / 17.5);
    float mR2 = 25.8 * exp(-pow(dot(pR2, pR2) + 0.001, 0.62));
    vec2 pR3 = vec2((x - 66.0) / 22.0, (z - 76.0) / 20.5);
    float mR3 = 29.2 * exp(-pow(dot(pR3, pR3) + 0.001, 0.68));
    // Secondary crisp granite buttress jutting forward beneath the right glacier bench.
    vec2 pRBut = vec2((x - 14.5) / 11.0, (z - 88.0) / 10.0);
    float mRBut = 8.4 * exp(-pow(dot(pRBut, pRBut) + 0.001, 0.72));

    // Subtle concave upper glacier cirque benches sculpted into left and right massifs so snow rests on ledges.
    float leftBench = 3.2 * exp(-sq((x + 41.0) / 15.0) - sq((z - 92.0) / 10.0));
    float rightBench = 4.0 * exp(-sq((x - 31.0) / 18.0) - sq((z - 89.0) / 10.5));

    float peakMass = max(max(mL1, max(mL2, mL3)), max(max(mMid, mMidSub), max(mR1, max(mR2, mR3))));
    float macroH = max(bowlBase + peakMass + mRBut * 0.55 - colCut - leftBench - rightBench, max(leftWall, rightWall));

    // Craggy glaciated granite aretes, steep dihedral buttresses, and vertical couloir gullies.
    vec2 cragUV = vec2(x * 0.062, z * 0.056);
    float rA = cirqueRidge(cragUV + vec2(3.1, -1.8));
    float rB = cirqueRidge(cragUV * 2.35 + vec2(rA * 0.80, -rA * 0.60));
    float rC = 1.0 - abs(2.0 * noise2(cragUV * 5.2 + vec2(rB * 0.95)) - 1.0);

    // Steep vertical rock chutes slicing down the granite headwalls.
    float chute = abs(noise2(vec2(x * 0.24 + rA * 1.85, z * 0.072)) - 0.5);
    float carve = (1.0 - smoothstep(0.015, 0.135, chute)) * 3.1 * smoothstep(6.5, 19.5, macroH);
    float crag = (rA * 0.52 + rB * 0.34 + rC * rC * 0.14 - 0.33) * 10.2 * smoothstep(3.0, 17.5, macroH);

    // Smoothly flared scree ramp at the waterline so talus cones enter the cove organically.
    float shoreRamp = smoothstep(-2.2, 15.5, back);
    float rib = abs(2.0*noise2(vec2(0.58*x+0.11*z,0.24*z+0.88*rA))-1.0);
    float lip = 1.1*(rib-0.48)*smoothstep(2.5,11.0,macroH);
    float h = (macroH + crag - carve + lip) * shoreRamp - 1.2 * (1.0 - shoreRamp);
    return h*(1.02-0.23*smoothstep(32.0,68.0,x));
}
// Survey the cirque radially. Adjacent heights share a texel so the sky
// and the mirrored range can resolve even very narrow rock pinnacles.
vec4 draw(vec2 pixel) {
    float angle = (pixel.x/1152.0-0.5)*2.10;
    vec2 axis = vec2(sin(angle),cos(angle));
    vec2 eye = vec2(0.45*sin(fract(travel)*TAU),0.0);
    float d = 24.0+floor(pixel.y)*3.0;
    return vec4(cirqueHeight(eye+d*axis),
                cirqueHeight(eye+(d+0.75)*axis),
                cirqueHeight(eye+(d+1.50)*axis),
                cirqueHeight(eye+(d+2.25)*axis));
}

void main() { fragColor = draw(gl_FragCoord.xy); }
