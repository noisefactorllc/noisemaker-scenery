// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    alpenglow: f32,
    snow: f32,
    clarity: f32,
    ripples: f32,
    mist: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

const TAU: f32 = 6.28318530718;

fn sq(x: f32) -> f32 { return x * x; }

fn hash21(p: vec2f) -> f32 {
    var p3: vec3f = fract(vec3f(p.xyx) * 0.1031);
    p3 += vec3f(dot(p3, p3.yzx + vec3f(33.33)));
    return fract((p3.x + p3.y) * p3.z);
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f * f * (vec2f(3.0) - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2f(1.0, 0.0)), u.x),
               mix(hash21(i + vec2f(0.0, 1.0)), hash21(i + vec2f(1.0, 1.0)), u.x), u.y);
}

// Sharp ridged multifractal noise for craggy glaciated granite horns, vertical headwalls, and aretes.
fn cirqueRidge(q: vec2f) -> f32 {
    var p: vec2f = q;
    var s: f32 = 0.0;
    var a: f32 = 0.52;
    var w: f32 = 1.0;
    for (var i: i32 = 0; i < 4; i++) {
        var n: f32 = 1.0 - abs(2.0 * noise2(p) - 1.0);
        n = n * n * w;
        w = clamp(n * 1.78, 0.20, 1.0);
        s += a * n;
        p = vec2f(1.64 * p.x - 1.20 * p.y, 1.20 * p.x + 1.64 * p.y) + vec2f(9.7, -6.3);
        a *= 0.49;
    }
    return s;
}

// Curved U-shaped far tarn shoreline distance (closest along flanking walls, deepest in central scree cove).
fn cirqueShoreZ(x: f32) -> f32 {
    return 74.0 - 0.0080 * x * x;
}

// 3D world-space U-shaped alpine granite cirque elevation (y = 0 at tarn waterline, dist ~ 30..146).
// Sculpted with sharp jagged granite peaks, recessed concave upper glacier shelves, sheer vertical
// headwall buttresses below the glaciers, and sweeping central + right talus aprons.
fn cirqueHeight(xz: vec2f) -> f32 {
    var x: f32 = xz.x;
    var z: f32 = xz.y;
    var shoreZ: f32 = cirqueShoreZ(x);
    var back: f32 = z - shoreZ;
    if (back < -8.0) { return -2.0; }

    // Amphitheater base: smooth talus ramp rising cleanly from shoreline into steep headwalls.
    var talusFoot: f32 = smoothstep(-2.0, 22.0, back) * 7.8;
    var headwallStep: f32 = smoothstep(14.0, 34.0, back) * 9.2;
    var upperBowl: f32 = smoothstep(32.0, 56.0, back) * 7.2;
    var bowlBase: f32 = talusFoot + headwallStep + upperBowl;

    // Flanking steep alpine valley walls hugging left and right borders.
    var leftWall: f32 = smoothstep(34.0, 82.0, -x) * smoothstep(-4.0, 34.0, back) * 20.5;
    var rightWall: f32 = smoothstep(30.0, 80.0, x) * smoothstep(-5.0, 32.0, back) * 29.5;

    // Left glaciated massif: jagged outer twin peaks + steep inner horn above a recessed glacier bowl.
    var pL1: vec2f = vec2f((x + 56.0) / 17.5, (z - 94.0) / 16.5);
    var mL1: f32 = 13.0 * exp(-pow(dot(pL1, pL1) + 0.001, 0.66));
    var pL2: vec2f = vec2f((x + 38.0) / 14.5, (z - 102.0) / 15.0);
    var mL2: f32 = 17.4 * exp(-pow(dot(pL2, pL2) + 0.001, 0.62));
    var pL3: vec2f = vec2f((x + 25.0) / 12.0, (z - 96.0) / 13.5);
    var mL3: f32 = 16.0 * exp(-pow(dot(pL3, pL3) + 0.001, 0.64));

    // Recessed central sentinel pyramid tooth framed between dramatic glacial U-cols.
    var pMid: vec2f = vec2f((x + 6.5) / 11.8, (z - 115.0) / 14.0);
    var mMid: f32 = 15.6 * exp(-pow(dot(pMid, pMid) + 0.001, 0.62));
    var pMidSub: vec2f = vec2f((x + 12.0) / 7.5, (z - 112.0) / 10.5);
    var mMidSub: f32 = 11.2 * exp(-pow(dot(pMidSub, pMidSub) + 0.001, 0.66));

    // Glacial saddle cols + hanging center glacier chute carved cleanly around the central tooth.
    var colCut: f32 = 7.8 * exp(-sq((x - 4.0) / 14.0) - sq((z - 102.0) / 21.0))
                 + 6.4 * exp(-sq((x + 17.5) / 10.5) - sq((z - 104.0) / 19.0))
                 + 4.2 * exp(-sq((x + 6.5) / 9.0) - sq((z - 93.0) / 13.0));

    // Dominant serrated sunlit right alpine ridge soaring cleanly toward top-right corner.
    var pR1: vec2f = vec2f((x - 20.5) / 14.5, (z - 101.0) / 16.0);
    var mR1: f32 = 19.8 * exp(-pow(dot(pR1, pR1) + 0.001, 0.63));
    var pR2: vec2f = vec2f((x - 41.5) / 18.0, (z - 92.0) / 17.5);
    var mR2: f32 = 25.8 * exp(-pow(dot(pR2, pR2) + 0.001, 0.62));
    var pR3: vec2f = vec2f((x - 66.0) / 22.0, (z - 76.0) / 20.5);
    var mR3: f32 = 29.2 * exp(-pow(dot(pR3, pR3) + 0.001, 0.68));
    // Secondary crisp granite buttress jutting forward beneath the right glacier bench.
    var pRBut: vec2f = vec2f((x - 14.5) / 11.0, (z - 88.0) / 10.0);
    var mRBut: f32 = 8.4 * exp(-pow(dot(pRBut, pRBut) + 0.001, 0.72));

    // Subtle concave upper glacier cirque benches sculpted into left and right massifs so snow rests on ledges.
    var leftBench: f32 = 3.2 * exp(-sq((x + 41.0) / 15.0) - sq((z - 92.0) / 10.0));
    var rightBench: f32 = 4.0 * exp(-sq((x - 31.0) / 18.0) - sq((z - 89.0) / 10.5));

    var peakMass: f32 = max(max(mL1, max(mL2, mL3)), max(max(mMid, mMidSub), max(mR1, max(mR2, mR3))));
    var macroH: f32 = max(bowlBase + peakMass + mRBut * 0.55 - colCut - leftBench - rightBench, max(leftWall, rightWall));

    // Craggy glaciated granite aretes, steep dihedral buttresses, and vertical couloir gullies.
    var cragUV: vec2f = vec2f(x * 0.062, z * 0.056);
    var rA: f32 = cirqueRidge(cragUV + vec2f(3.1, -1.8));
    var rB: f32 = cirqueRidge(cragUV * 2.35 + vec2f(rA * 0.80, -rA * 0.60));
    var rC: f32 = 1.0 - abs(2.0 * noise2(cragUV * 5.2 + vec2f(rB * 0.95)) - 1.0);

    // Steep vertical rock chutes slicing down the granite headwalls.
    var chute: f32 = abs(noise2(vec2f(x * 0.24 + rA * 1.85, z * 0.072)) - 0.5);
    var carve: f32 = (1.0 - smoothstep(0.015, 0.135, chute)) * 3.1 * smoothstep(6.5, 19.5, macroH);
    var crag: f32 = (rA * 0.52 + rB * 0.34 + rC * rC * 0.14 - 0.33) * 10.2 * smoothstep(3.0, 17.5, macroH);

    // Smoothly flared scree ramp at the waterline so talus cones enter the cove organically.
    var shoreRamp: f32 = smoothstep(-2.2, 15.5, back);
    var rib: f32 = abs(2.0*noise2(vec2f(0.58*x+0.11*z,0.24*z+0.88*rA))-1.0);
    var lip: f32 = 1.1*(rib-0.48)*smoothstep(2.5,11.0,macroH);
    var h: f32 = (macroH + crag - carve + lip) * shoreRamp - 1.2 * (1.0 - shoreRamp);
    return h*(1.02-0.23*smoothstep(32.0,68.0,x));
}
// Survey the cirque radially. Adjacent heights share a texel so the sky
// and the mirrored range can resolve even very narrow rock pinnacles.
fn draw(pixel: vec2f) -> vec4f {
    var angle: f32 = (pixel.x/1152.0-0.5)*2.10;
    var axis: vec2f = vec2f(sin(angle),cos(angle));
    var eye: vec2f = vec2f(0.45*sin(fract(uniforms.travel)*TAU),0.0);
    var d: f32 = 24.0+floor(pixel.y)*3.0;
    return vec4f(cirqueHeight(eye+d*axis),
                cirqueHeight(eye+(d+0.75)*axis),
                cirqueHeight(eye+(d+1.50)*axis),
                cirqueHeight(eye+(d+2.25)*axis));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
