// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    wind: f32,
    spray: f32,
    daylight: f32,
    caustics: f32,
    breakers: f32,
    cloudsHigh: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

// Match the corner hashes in both axes of the repeating reef bed.
fn periodic(p: vec2f, n: f32) -> f32 {
    var period: vec2f = vec2f(n,floor(0.66666667*n+0.5));
    var q: vec2f = p*period/vec2f(12.0,8.0);
    var cell: vec2f = floor(q);
    var lo: vec2f = cell-period*floor(cell/period);
    var hi: vec2f = lo+vec2f(1.0);
    hi -= period*floor(hi/period);
    var f: vec2f = fract(q);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(lo),hashCell(vec2f(hi.x,lo.y)),f.x),
               mix(hashCell(vec2f(lo.x,hi.y)),hashCell(hi),f.x),f.y);
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = (pixel-vec2f(0.5))/72.0;
    var s: f32 = periodic(p,11.0);
    var rock: f32 = periodic(p+vec2f(0.241*s),18.0);
    var b: f32 = periodic(p,47.0);
    var g: f32 = periodic(p+vec2f(0.07*b),121.0);
    var sand: f32 = periodic(p,281.0);
    var coral: f32 = smoothstep(0.637,0.796,s*0.58+0.34*rock+0.194*b+0.119*g);
    var h: f32 = -1.047+0.114*s+0.019*b+0.006*g+0.001*sand;
    h += coral*(0.37+0.079*g+0.077*b+0.047*sand);
    return vec4f(h,coral,b,g);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
