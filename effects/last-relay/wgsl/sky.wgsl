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
    var t: f32 = 6.28318530718 * fract(uniforms.time);
    var uv: vec2f = pixel / vec2f(512.0, 256.0);
    var az: f32 = (uv.x - 0.5) * 3.14159265;
    var el: f32 = -0.06 + uv.y * 1.18;

    var ray: vec3f = normalize(vec3f(sin(az) * cos(el), sin(el), cos(az) * cos(el)));
    var slope: vec2f = ray.xy / max(0.24, ray.z + 0.14);

    var drift1: vec2f = vec2f(0.28 * cos(t), 0.18 * sin(t));
    var drift2: vec2f = vec2f(-0.16 * sin(t), 0.14 * cos(t));

    var q: vec2f = vec2f(slope.x * 1.75, slope.y * 2.55) + drift1;
    var w1: f32 = fbm(q * 1.3 + vec2f(2.1, 4.7));
    var w2: f32 = fbm(q * 2.3 + vec2f(w1 * 1.85, -w1 * 1.25) + drift2);
    var billow: f32 = fbm(q * 1.6 + vec2f(w2 * 1.55, w1 * 1.1));
    var detail: f32 = fbm(q * 4.8 + vec2f(w2 * 2.2, -billow * 1.6));
    var billowUp: f32 = fbm((q + vec2f(0.05, 0.14)) * 1.6 + vec2f(w2 * 1.55, w1 * 1.1));
    var ridgeLit: f32 = sat((billow - billowUp) * 3.8 + 0.32);

    var surge1: f32 = pow(sat(0.46 + 0.54 * sin(t - 0.45) + 0.24 * sin(3.0 * t + 0.55)), 2.8);
    var surge2: f32 = pow(sat(0.42 + 0.58 * cos(2.0 * t + 1.05)), 3.6);
    var flash: f32 = (0.30 + 0.70 * uniforms.ion) * (0.42 + 1.35 * surge1 + 0.48 * surge2);

    var dMain: f32 = length((slope - vec2f(0.42, 0.36)) * vec2f(0.88, 1.15));
    var dMid: f32 = length((slope - vec2f(0.06, 0.22)) * vec2f(0.85, 1.25));
    var dSub: f32 = length(slope - vec2f(-0.12, 0.14));
    var coreGlow: f32 = exp(-2.2 * dMain) * (0.68 + 1.35 * surge1)
                      + 0.48 * exp(-2.6 * dMid) * (0.45 + 0.75 * surge1)
                      + 0.42 * exp(-3.8 * dSub) * (0.32 + 0.95 * surge2);

    var hFactor: f32 = smoothstep(-0.04, 0.54, ray.y);
    var thick: f32 = smoothstep(0.24, 0.76, billow * 0.76 + detail * 0.32);
    var vent: f32 = pow(sat(1.0 - thick), 1.35);
    var silverEdge: f32 = sat(smoothstep(0.32, 0.70, detail) * (1.0 - smoothstep(0.50, 0.84, billow)));

    var darkBelly: vec3f = vec3f(0.016, 0.026, 0.022);
    var slateOlive: vec3f = vec3f(0.068, 0.098, 0.072);
    var mossHaze: vec3f = vec3f(0.185, 0.235, 0.180);
    var electricSage: vec3f = vec3f(0.74, 1.04, 0.72);

    var col: vec3f = mix(mossHaze, darkBelly, pow(hFactor, 0.62));
    var cloudBody: vec3f = mix(darkBelly * 0.75, slateOlive, ridgeLit * (0.38 + 0.62 * detail));
    col = mix(col, cloudBody, thick * 0.94);

    col += electricSage * (vent * 0.95 + silverEdge * 0.72) * (0.24 + 1.18 * coreGlow * flash);
    col += vec3f(0.95, 1.35, 0.85) * exp(-5.2 * dMain) * (0.18 + 0.82 * vent) * flash;

    var rainSheet: f32 = fbm(vec2f(slope.x * 12.0 + slope.y * 2.6 + 0.18 * sin(t), slope.y * 1.3));
    var rainBand: f32 = (1.0 - smoothstep(-0.02, 0.26, ray.y)) * smoothstep(0.38, 0.78, rainSheet);
    col = mix(col, mix(mossHaze * 0.72, electricSage * 0.52, 0.38 * coreGlow * flash), rainBand * (0.24 + 0.36 * uniforms.veil));

    return vec4f(max(col, vec3f(0.0)), vent);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
