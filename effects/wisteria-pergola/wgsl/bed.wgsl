// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    blossom: f32,
    sunbeams: f32,
    breeze: f32,
    moss: f32,
    petals: f32,
    drift: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn residue(x: f32, p: f32) -> f32 { return x-p*floor(x/p); }
// Only integral row names come through here. Division followed by
// fract can round a row down by one after the walk wraps.

fn bendX(z: f32) -> f32 {
    var a: f32 = z*0.2617993878;
    return 1.117*sin(a)-0.351*cos(2.0*a+0.45);
}

fn field(p: vec2f, period: f32) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    var y: f32 = i.y-period*floor(i.y/period);
    var z: f32 = y+1.0;
    if (z>=period) { z=0.0; }
    return mix(mix(hashCell(vec2f(i.x,y)),hashCell(vec2f(i.x+1.0,y)),f.x),
               mix(hashCell(vec2f(i.x,z)),hashCell(vec2f(i.x+1.0,z)),f.x),f.y);
}
fn periodic(p: vec2f, freq: f32) -> f32 { return field(p*freq,24.0*freq); }

fn draw(pixel: vec2f) -> vec4f {
    var xz: vec2f = (pixel-vec2f(256.0,0.0))/32.0;
    var z: f32 = xz.y;
    var dx: f32 = xz.x-bendX(z);
    var x: f32 = abs(dx);
    var seed: f32 = 3.0*step(0.0,dx);
    var a: f32 = periodic(xz,1.0);
    var b: f32 = periodic(xz,3.0);
    var c: f32 = periodic(xz,9.0);
    var d: f32 = periodic(xz,23.0);
    var thicket: f32 = smoothstep(1.39,5.93,x);
    var earth: f32 = 0.033+0.019*b+0.099*a+0.041*c+0.027*d;
    earth += thicket*(0.831+1.071*a+0.48*b+0.211*c+0.187*d);
    var kerb: f32 = 1.341+0.049*(a-0.5)+0.03*(b-0.5);
    var w: f32 = abs(x-kerb);
    var paving: vec2f = vec2f(dx*1.43,z*1.75);
    var row: f32 = floor(paving.y);
    var block: f32 = hashCell(vec2f(residue(row,42.0),1.0));
    paving.x += block+0.11*b+0.18*fract(row*0.5);
    var id: f32 = hashCell(vec2f(floor(paving.x),residue(row,42.0)));
    var gaps: vec2f = abs(fract(paving)-vec2f(0.5));
    var chipped: f32 = 0.041*(d-0.5)+0.02*(c-0.5);
    var joint: f32 = min(0.5-max(gaps.x,gaps.y),0.643-length(gaps))+chipped;
    var stone: f32 = smoothstep(0.001,0.065,joint);
    var grade: f32 = 0.006+0.019*a+0.021*b+0.009*c+0.014*d;
    var h: f32 = grade+stone*(0.031+0.016*id);
    var layer: f32 = 0.0;
    if (x>kerb-0.14) {
        var course: f32 = z*2.0+0.23*seed;
        var f: f32 = hashCell(vec2f(seed,residue(floor(course),48.0)));
        var rim: f32 = min(0.124-w,0.25-0.5*abs(fract(course)-0.5))+0.39*chipped;
        h = mix(max(0.048,earth*smoothstep(kerb-0.169,kerb+0.14,x)),0.221+0.037*f+0.019*c+0.008*d,smoothstep(-0.017,0.026,rim));
        layer = smoothstep(kerb+0.089,kerb+0.171,x);
        id = f;
        stone = 0.731+0.181*b;
    }
    return vec4f(h,stone,layer,id);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
