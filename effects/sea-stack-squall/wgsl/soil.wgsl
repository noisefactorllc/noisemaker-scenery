// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    swell: f32,
    squall: f32,
    horizonBreak: f32,
    spray: f32,
    basalt: f32,
    drift: f32,
    exposure: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 36.0;

fn sq(x: f32) -> f32 { return x * x; }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2Z(p: vec2f, repY: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f * f * (vec2f(3.0) - 2.0 * f);
    var y0: f32 = wrapMod(i.y, repY);
    var y1: f32 = wrapMod(i.y + 1.0, repY);
    return mix(
        mix(hash21(vec2f(i.x, y0)), hash21(vec2f(i.x + 1.0, y0)), u.x),
        mix(hash21(vec2f(i.x, y1)), hash21(vec2f(i.x + 1.0, y1)), u.x),
        u.y
    );
}

fn fbm3Z(p: vec2f, repY: f32) -> f32 {
    var v: f32 = 0.0;
    var a: f32 = 0.52;
    var q: vec2f = p;
    var r: f32 = repY;
    for (var i: i32 = 0; i < 3; i++) {
        v += a * noise2Z(q, r);
        q = vec2f(q.x * 2.0 + 7.13, q.y * 2.0);
        r *= 2.0;
        a *= 0.48;
    }
    return v;
}

fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = fract(uniforms.time)*TAU;
    var p: vec2f = (floor(pixel)-vec2f(192.0,0.0))/12.0;
    var z: f32 = p.y+fract(uniforms.travel)*36.0;
    var q: vec2f = vec2f(p.x,z);
    var height: f32 = sin(dot(q,vec2f(0.43,TAU/9.0))+2.0*t);
    var crest: f32 = cos(dot(q,vec2f(-0.89,TAU/6.0))+3.0*t+0.391*height);
    var roll: f32 = sin(dot(q,vec2f(1.01,TAU/3.0))+4.0*t+0.31*crest);
    var fold: f32 = 0.57*height+0.31*crest+0.21*roll;
    var noise: f32 = fbm3Z(q*vec2f(1.37,44.0/36.0)+vec2f(0.27*sin(t),0.53*cos(t)),44.0);
    var wave: f32 = fold+0.21*sq(fold)+0.53*(noise-0.51);
    var gain: f32 = 0.19+0.329*uniforms.swell;
    var sea: f32 = gain*wave*(1.0-smoothstep(24.0,35.0,p.y));
    var coast: f32 = 1.0-smoothstep(14.51,15.73,abs(p.x));
    return vec4f(sea*coast,height,crest,fold);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
