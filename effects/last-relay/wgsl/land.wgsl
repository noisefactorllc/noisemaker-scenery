// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    motes: f32,
    focus: f32,
    scan: f32,
    ion: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x)) * 1597334677u) ^ (u32(i32(p.y)) * 3812015801u);
    h = (h ^ (h >> 16u)) * 2246822519u;
    h = (h ^ (h >> 13u)) * 3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f * f * (vec2f(3.0) - 2.0 * f);
    return mix(mix(hashCell(i), hashCell(i + vec2f(1.0, 0.0)), f.x),
               mix(hashCell(i + vec2f(0.0, 1.0)), hashCell(i + vec2f(1.0)), f.x), f.y);
}

fn fbm(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.5;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 6; i++) {
        v += a * noise2(p);
        p = vec2f(1.63 * p.x - 1.25 * p.y, 1.25 * p.x + 1.63 * p.y) + vec2f(8.31, 3.17);
        a *= 0.5;
    }
    return v;
}

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x: f32) -> f32 { return x * x; }

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = (pixel - vec2f(256.0, 48.0)) * 0.125;

    var broad: f32 = fbm(p * 0.072 + vec2f(4.2, -1.9));
    var mid: f32 = fbm(p * 0.24 + vec2f(-3.1, 7.4));
    var tussock: f32 = fbm(p * 0.92 + vec2f(11.3, 2.7));
    var ridgeN: f32 = 1.0 - abs(fbm(p * 0.48 + vec2f(2.6, -5.8)) - 0.5) * 2.0;
    var crag: f32 = sq(sat(ridgeN));

    var distRise: f32 = smoothstep(12.0, 48.0, p.y) * (2.15 + 1.65 * broad);
    var flankRise: f32 = smoothstep(5.5, 22.0, abs(p.x + 0.6 * sin(p.y * 0.12))) * (1.25 + 0.85 * broad);

    var poolCenter: f32 = 0.35 + 1.35 * sin(p.y * 0.26 - 0.5) + 0.45 * cos(p.y * 0.57);
    var poolDist: f32 = length(vec2f((p.x - poolCenter) * 0.27, (p.y - 8.2) * 0.125));
    var basin: f32 = 1.0 - smoothstep(0.62, 1.38, poolDist + 0.38 * (mid - 0.5));

    var leftBank: f32 = exp(-sq(length((p - vec2f(-4.4, 5.4)) * vec2f(0.34, 0.25)))) * 0.82;
    var rightBank: f32 = exp(-sq(length((p - vec2f(5.4, 6.2)) * vec2f(0.28, 0.22)))) * 1.08;
    var heroMound: f32 = exp(-sq(length((p - vec2f(-5.4, 13.0)) * vec2f(0.22, 0.22)))) * 0.68;
    var rightDishKnoll: f32 = exp(-sq(length((p - vec2f(6.6, 19.6)) * vec2f(0.18, 0.18)))) * 0.85;

    var h: f32 = 0.14 + distRise + flankRise + leftBank + rightBank + heroMound + rightDishKnoll;
    h += (mid - 0.48) * 0.58 + (tussock - 0.5) * 0.24;

    var islet: f32 = smoothstep(0.64, 0.84, tussock) * 0.26;
    h -= basin * (0.56 - islet);

    var camClear: f32 = exp(-sq(length((p - vec2f(-0.2, -0.4)) * vec2f(0.26, 0.24))));
    h = mix(h, 0.10 + 0.09 * tussock, camClear * 0.58);

    var rockZone: f32 = smoothstep(0.30, 0.72, crag * 0.72 + rightBank * 0.85 + leftBank * 0.65 + smoothstep(0.65, 2.4, h) * 0.30);
    var rockLift: f32 = rockZone * smoothstep(0.42, 0.84, crag * 0.6 + tussock * 0.4) * 0.38;
    h += rockLift;

    var rockMask: f32 = sat(rockZone * smoothstep(0.32, 0.68, crag * 0.55 + tussock * 0.55));
    var mossMask: f32 = sat(smoothstep(-0.02, 0.26, h) * (0.62 + 0.62 * mid - 0.76 * rockMask));
    var wetMask: f32 = sat(1.0 - smoothstep(-0.04, 0.36, h));

    return vec4f(h, rockMask, mossMask, wetMask);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
