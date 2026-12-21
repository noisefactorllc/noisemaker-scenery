// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    rift: f32,
    sunHeight: f32,
    dust: f32,
    wind: f32,
    ash: f32,
    unfold: f32,
    upheaval: f32,
    particles: f32,
    focus: f32,
    aperture: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

// Integer avalanche keeps the same masonry and rock field on both backends.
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

fn strata(origin: vec2f) -> f32 {
    var p: vec2f = origin;
    var v: f32 = 0.0;
    var a: f32 = 0.52;
    for (var i: i32 = 0; i < 5; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

// One row per distant range. The view direction along X is shared
// by all pixels in a screen column, even on a portrait canvas.
fn draw(pixel: vec2f) -> vec4f {
    var orbit: f32 = sin(6.28318530718*fract(uniforms.time));
    var eyeX: f32 = (uniforms.travel-0.5)*72.0;
    var film: f32 = (pixel.x/uniforms.resolution.x-0.5)*max(uniforms.resolution.x/uniforms.resolution.y,1.37);
    var viewX: f32 = (film-0.002*eyeX+0.09*orbit)/1.13;
    var k: f32 = floor(pixel.y);
    var x: f32 = viewX+eyeX/(165.0-32.0*k)+k*9.3;
    var ridge: f32 = strata(vec2f(5.0*x,12.0+k));
    var ruins: f32 = hashCell(vec2f(floor(x*230.0),k));
    var tower: f32 = pow(ruins,8.0);
    var shelf: f32 = strata(vec2f(6.3*x-0.45*k,12.1-k));
    var mesa: f32 = smoothstep(0.51,0.583,shelf);
    var escarpment: f32 = 0.051*mesa*(1.0-0.3*k);
    var edge: f32 = 0.18*ridge-0.051-0.023*k+0.028*tower;
    edge += escarpment+0.036*smoothstep(0.34,0.78,shelf);
    return vec4f(x,edge,tower,shelf);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
