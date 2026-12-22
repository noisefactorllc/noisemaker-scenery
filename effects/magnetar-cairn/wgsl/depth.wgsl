// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    umbra: f32,
    storm: f32,
    corona: f32,
    current: f32,
    flux: f32,
    lift: f32,
    mercury: f32,
    roughness: f32,
    dustfall: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var bedTex: texture_2d<f32>;
@group(0) @binding(2) var crestTex: texture_2d<f32>;
@group(0) @binding(3) var spanTex: texture_2d<f32>;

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
    for (var i: i32 = 0; i < 4; i++) {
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

fn bell(x: f32) -> f32 { return exp(-x*x); }
fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = clockPhase();
    var x: f32 = 2.18*(uniforms.travel-0.5)+0.366*sin(2.0*t);
    var y: f32 = 1.614+0.761*(uniforms.altitude-0.5)+0.053*sin(t*3.0);
    var z: f32 = 2.99*(uniforms.approach-0.5);
    return vec3f(x,y,z);
}

fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = clockPhase();
    var up: f32 = 1.0-smoothstep(0.62,1.55,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,uniforms.resolution.x*1.188);
    p = turn(p,0.032*sin(2.0*t+0.451));
    var yz: vec2f = turn(vec2f(p.y,0.967-0.437*up-0.061*(uniforms.approach-0.5)),-0.003+0.064*(uniforms.altitude-0.5)+0.024*cos(t+0.17));
    var xz: vec2f = turn(vec2f(p.x,yz.y),0.127*(uniforms.travel-0.5)+0.079*up+0.056*sin(t));
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn ridge(d: f32, w: f32) -> f32 { return exp(-sq(d/w)); }

fn eclipseAxis(t: f32) -> vec3f {
    return normalize(vec3f(0.342+0.026*cos(t),0.332+0.019*sin(t),1.0));
}

fn distanceAt(z: f32) -> f32 { return 0.191+z*(0.0131+0.000241*z); }
fn sampleBed(ix: i32, iz: i32, u: f32) -> vec4f {
    var q: vec2i = vec2i(ix,clamp(iz,0,511));
    return mix(textureLoad(bedTex,q,0),textureLoad(bedTex,q+vec2i(1,0),0),u);
}

// Angular bounds let empty slabs pass without touching the fine sections.
// Once a crossing is found, intersect the height chord in world space.
fn draw(uv: vec2f) -> vec4f {
    var rd: vec3f = viewRay(uv);
    var eye: vec3f = camera();
    var flatLen: f32 = length(rd.xz);
    var slope: f32 = rd.y/max(flatLen,0.00001);
    var theta: f32 = atan2(rd.x,rd.z);
    var x: f32 = clamp(1536.0*(theta/2.431+0.5)-0.5,1.0,1533.999);
    var ix: i32 = i32(x);
    var u: f32 = fract(x);
    var bound: vec4f = textureLoad(spanTex,vec2i(ix,0),0);
    if (slope>bound.w) { return vec4f(202.0,x,0.0,0.0); }
    var first: i32 = 0;
    if (slope>bound.x) { first = 8; }
    if (slope>bound.y) { first = 16; }
    if (slope>bound.z) { first = 24; }
    for (var j: i32 = first; j<32; j++) {
        var high: vec4f = max(textureLoad(crestTex,vec2i(ix,j),0),textureLoad(crestTex,vec2i(ix+1,j),0));
        if (slope>high.w) { continue; }
        for (var i: i32 = 0; i<16; i++) {
            if (slope>high[i/4]) { continue; }
            var z: i32 = j*16+i;
            var p: vec4f = sampleBed(ix,z,u);
            if (slope>p.x) { continue; }
            var r: f32 = distanceAt(f32(z)+0.5);
            var r0: f32 = distanceAt(f32(z)-0.5);
            var prev: vec4f = sampleBed(ix,z-1,u);
            var y0: f32 = eye.y+slope*r0-prev.w;
            var y1: f32 = eye.y+slope*r-p.w;
            var k: f32 = sat(y0/max(0.000001,y0-y1));
            return vec4f(mix(r0,r,k)/flatLen,x,f32(z)-1.0+k,mix(prev.y,p.y,k));
        }
    }
    return vec4f(202.0,x,0.0,0.0);
}

@fragment
fn main(@location(0) uv: vec2f) -> @location(0) vec4f {
    return draw(vec2f(uv.x,1.0-uv.y));
}
