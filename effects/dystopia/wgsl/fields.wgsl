// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

// Cache the animated terrain height and dust density in separate texture channels.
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

fn basin(p: vec2f) -> f32 {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    var wave: f32 = sin(0.61*p.x+0.36*p.y-2.0*phase+1.6*sin(p.y*0.28+phase));
    var channel: f32 = abs(7.2*sin((p.x-1.85*sin(p.y*0.34)-0.055*p.y)*0.14));
    var heave: f32 = uniforms.upheaval*pow(0.5+0.5*wave,4.0);
    var bed: f32 = smoothstep(0.92,6.4,channel+1.9*noise2(p*0.65));
    var q: vec2f = p*vec2f(0.34,0.56);
    var ridge: f32 = strata(q+vec2f(noise2(q*1.7),0.0));
    return 0.035*ridge+bed*((1.42+2.0*heave)*ridge*ridge-0.085+0.47*heave);
}


@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f {
    let uv = pos.xy/768.0;
    var origin: vec2f = floor(vec2f((uniforms.travel-0.5)*72.0,(uniforms.approach-0.5)*10.0)*16.0)/16.0;
    // Red stores terrain height. Green stores the drifting dust density field.
    var groundPoint: vec2f = origin+(uv-vec2f(0.5,0.0))*48.0;
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    var orbit: vec2f = vec2f(cos(phase),sin(phase));
    var p: vec2f = uv*vec2f(24.0,16.0)-vec2f(10.0,3.0);
    var billow: f32 = strata(p+0.35*vec2f(noise2(p*2.1+orbit*0.2),noise2(p*1.7)));
    // Cache finer shear in the same volume slice as the broad dust banks.
    var streak: vec2f = p*vec2f(1.9,5.8)+vec2f(0.73,1.37)*(billow-0.5)+orbit*0.56;
    var gust: f32 = noise2(streak)+0.44*noise2(2.47*streak+orbit);
    return vec4f(basin(groundPoint),billow,gust,1.0);
}
