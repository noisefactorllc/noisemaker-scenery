// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    rain: f32,
    lanterns: f32,
    mist: f32,
    wind: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;

fn wrapMod(x: f32, m: f32) -> f32 { return x - m * floor(x / m); }

fn hash21(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(floor(p.x*71.0+4.0)))*1597334677u) ^ (u32(i32(floor(p.y*83.0+3.0)))*3812015801u);
    h = (h^(h>>16u))*2246822519u;
    h = (h^(h>>13u))*3266489917u;
    return f32(h^(h>>16u))*2.32830643654e-10;
}

fn pathX(z: f32) -> f32 {
    var a: f32 = z*(TAU/PERIOD_Z);
    return 0.807*sin(a+0.21)-0.339*cos(2.0*a+0.32)+0.16*sin(3.0*a-1.13);
}
fn camera(t: f32) -> vec3f {
    var z: f32 = fract(uniforms.time)*PERIOD_Z+1.46*(uniforms.approach-0.5);
    var bob: f32 = 0.026*sin(4.0*t);
    return vec3f(pathX(z)+0.63*(uniforms.travel-0.5),1.473+0.37*(uniforms.altitude-0.5)+bob,z);
}
fn station(k: f32, side: f32) -> vec4f {
    var id: f32 = wrapMod(k,4.0);
    var seed: f32 = hash21(vec2f(id+6.0,side));
    var a: f32 = 0.75+0.21*seed;
    var z: f32 = (k+0.921+0.13*seed+0.11*side)*6.0;
    var offset: f32 = 1.69+0.11*seed;
    var plinth: f32 = -0.031;
    if (fract(k)>0.1) {
        offset = 1.97+0.18*seed;
        a = 0.624+0.091*seed;
        plinth = 0.019;
    }
    return vec4f(pathX(z)+side*offset,0.081*sin(z*TAU/12.0)+plinth,z,a);
}

// Share every lantern's base and scale between the eye and its mirror.
fn draw(pixel: vec2f) -> vec4f {
    var key: f32 = floor(camera(TAU*fract(uniforms.time)).z/6.0)-2.0;
    return station(key+0.5*floor(pixel.x),2.0*floor(pixel.y)-1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
