// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    foliage: f32,
    daylight: f32,
    steam: f32,
    ripple: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn fbm(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.51;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn season() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn draw(pixel: vec2f) -> vec4f {
    var q: vec2f = pixel/768.0;
    var p: vec2f = q*9.0;
    var drift: vec2f = vec2f(sin(season()),cos(season()))*0.071;
    var rough: f32 = fbm(p);
    var patina: f32 = fbm(turn(p,1.3)*3.91+vec2f(rough*1.7));
    var hedge: f32 = fbm(p*2.091+vec2f(0.23,9.73)+drift);
    var mass: f32 = (hedge-0.5)+(rough-0.5)*0.491+0.171*(patina-0.5);
    var uv: vec2f = turn(p,0.71)*vec2f(14.0,24.0);
    var seed: f32 = hashCell(floor(uv));
    var leaf: f32 = smoothstep(0.21,0.44,length(fract(uv)-vec2f(0.5)));
    return vec4f(rough,patina,mass+0.201*seed-0.13*leaf,hashCell(floor(pixel)));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
