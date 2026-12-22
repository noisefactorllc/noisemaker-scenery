// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    flight: f32,
    wingbeat: f32,
    silkTint: f32,
    lanterns: f32,
    mist: f32,
    ripples: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var bedTex: texture_2d<f32>;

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

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

fn polarity(x: f32) -> f32 { return 2.0*step(0.0,x)-1.0; }

fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var a: f32 = phase();
    return vec3f(0.179*(uniforms.travel-0.5)+0.041*sin(2.0*a),0.304+0.091*(uniforms.altitude-0.5)+0.018*sin(a*3.0),0.413*(uniforms.approach-0.5));
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = phase();
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.33);
    p = turn(p,0.014*sin(t));
    var yz: vec2f = turn(vec2f(p.y,1.011),-0.231+0.023*(uniforms.altitude-0.5));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.051*(uniforms.travel-0.5)-0.017*sin(t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}

// Angular footprint of the gill lights seen in the stream. A wider
// vertical lobe accounts for the spread of slopes across the ripples.
fn draw(pixel: vec2f) -> vec4f {
    var eye: vec3f = camera();
    eye.y = -eye.y;
    var slopes: vec2f = (pixel-vec2f(256.0,0.0))/vec2f(213.33333,133.33333);
    var shine: f32 = 0.0;
    var fall: f32 = 0.0;
    var t: f32 = phase();
    for (var i: i32 = 0; i<64; i++) {
        var head: vec4f = textureLoad(bedTex,vec2i(1,i),0);
        var diff: vec3f = head.xyz-eye;
        var inv: f32 = 1.0/max(0.017,diff.z);
        var x: f32 = diff.x*inv-slopes.x;
        if (abs(x)>0.61) { continue; }
        var radius: f32 = textureLoad(bedTex,vec2i(0,i),0).w*inv;
        var y: f32 = diff.y*inv-slopes.y;
        var w: f32 = radius+0.029;
        var power: f32 = (0.851+0.149*sin(2.0*t+head.w*93.4))*radius/w;
        shine += power*exp(-sq(x/w)-sq(y/(0.093+radius)));
        fall += power*exp(-sq(x/(w*1.49))-sq(y/(0.231+radius)));
    }
    return vec4f(shine,fall,0.0,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
