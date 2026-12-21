// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    surge: f32,
    altitude: f32,
    sunrays: f32,
    kelpGlow: f32,
    clarity: f32,
    school: f32,
    plankton: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var rootsTex: texture_2d<f32>;

const PI: f32 = 3.14159265359;
const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;
const SURF_Y: f32 = 9.4;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn sq(x: f32) -> f32 { return x * x; }
fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }
fn hash21(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}
fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    var u: vec2f = f * f * (vec2f(3.0) - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2f(1.0, 0.0)), u.x),
        mix(hash21(i + vec2f(0.0, 1.0)), hash21(i + vec2f(1.0, 1.0)), u.x),
        u.y
    );
}

// Seamless integer-periodic Y noise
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

fn phase() -> f32 { return TAU*fract(uniforms.time); }
fn shiftZ() -> f32 { return PERIOD_Z*fract(uniforms.travel); }
fn reefCenterX(z: f32) -> f32 {
    var a: f32 = z*0.2617993878;
    return 0.67*sin(a)-0.391*cos(2.0*a+0.5)+0.11*sin(3.0*a);
}
fn camera() -> vec3f {
    var t: f32 = phase();
    var yaw: f32 = (uniforms.surge-0.5)*0.91+0.139*sin(t);
    var lift: f32 = 2.769+(uniforms.altitude-0.5)*1.13+0.17*cos(t);
    return vec3f(0.761*reefCenterX(shiftZ())+yaw,lift,0.0);
}
fn viewRay(uv: vec2f) -> vec3f {
    var eye: vec3f = camera();
    var t: f32 = phase();
    var q: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.21);
    var a: f32 = 0.041*cos(2.0*t+0.37);
    q = q*cos(a)+vec2f(-q.y,q.x)*sin(a);
    var aim: vec3f = vec3f(reefCenterX(shiftZ()+9.71),3.01+0.17*sin(t),11.71);
    var dir: vec3f = normalize(aim-eye);
    var lateral: vec3f = normalize(cross(vec3f(0.0,1.0,0.0),dir));
    return normalize(dir*0.821+lateral*q.x+cross(dir,lateral)*q.y);
}
// Encode both ray slopes on a finite interval. Project the entire
// envelope including leaves which protrude into the central channel.
fn bounds(a: vec3f, b: vec3f) -> vec4f {
    var lo: f32 = max(0.0,a.z);
    var hi: f32 = max(0.0,b.z);
    var m: vec2f = mix(vec2f(lo),vec2f(hi),step(vec2f(0.0),a.xy));
    var n: vec2f = mix(vec2f(hi),vec2f(lo),step(vec2f(0.0),b.xy));
    var low: vec2f = a.xy/max(abs(a.xy)+m,vec2f(0.000001));
    var high: vec2f = b.xy/max(abs(b.xy)+n,vec2f(0.000001));
    return vec4f(low-vec2f(0.0001),high+vec2f(0.0001));
}
fn draw(pixel: vec2f) -> vec4f {
    var q: vec2f = floor(pixel);
    if (q.y>=72.0) { q.y -= 72.0; }
    var lo: vec2f = q/vec2f(48.0,36.0)-vec2f(1.0);
    var hi: vec2f = lo+vec2f(1.0)/vec2f(48.0,36.0);
    var eye: vec3f = camera();
    var result: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane<4; lane++) {
        var word: u32 = 0u;
        for (var i: i32 = 0; i<24; i++) {
            var fish: vec4f = textureLoad(poseTex,vec2i(lane*24+i,0),0);
            if (pixel.y>=72.0) { fish = textureLoad(rootsTex,vec2i(lane*24+i,2),0); }
            var radius: vec3f = vec3f(1.81*fish.w);
            var b: vec4f = bounds(fish.xyz-eye-radius,fish.xyz-eye+radius);
            var c: vec2f = min(hi-b.xy,b.zw-lo);
            if (min(c.x,c.y)>=0.0) { word = word | (1u<<u32(i)); }
        }
        result[lane] = f32(word);
    }
    return result;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
