// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sag: f32,
    sunrise: f32,
    overgrowth: f32,
    haze: f32,
    enamel: f32,
    swing: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var groveTex: texture_2d<f32>;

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

fn cycle() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn wrap(v: f32, per: f32) -> f32 { return per*fract(v/per+0.5)-0.5*per; }
fn bell(v: f32) -> f32 { return exp(-v*v); }
fn lineHeight(z: f32) -> f32 {
    var x: f32 = wrap(z-10.0,48.0)/24.0;
    return (x*x-1.0)*(1.171+0.511*uniforms.sag);
}
fn camera() -> vec3f {
    var z: f32 = 48.0*fract(uniforms.travel);
    var t: f32 = cycle();
    return vec3f(-2.031+0.17*sin(3.0*t)+0.191*(uniforms.approach-0.5),lineHeight(z)-3.041+(uniforms.altitude-0.5)*1.1,z);
}
fn viewRay(uv: vec2f) -> vec3f {
    var t: f32 = cycle();
    var tall: f32 = 1.0-smoothstep(0.69,1.59,uniforms.resolution.x/uniforms.resolution.y);
    var p: vec2f = (uv-vec2f(0.5))*uniforms.resolution/min(uniforms.resolution.y,1.157*uniforms.resolution.x);
    p = turn(p,0.023*sin(3.0*t+0.431)+0.009*cos(t));
    var yz: vec2f = turn(vec2f(p.y,1.11-0.32*tall),0.117+0.037*sin(2.0*t+0.171)+0.031*tall);
    var xz: vec2f = turn(vec2f(p.x,yz.y),-0.067-0.17*(uniforms.approach-0.5)-0.071*tall);
    return normalize(vec3f(xz.x,yz.x,xz.y));
}
fn sun() -> vec3f { return normalize(vec3f(-0.277,0.042+0.073*uniforms.sunrise,1.0)); }

// A screen tile subtends a cone in ray-slope space. Retain trees
// intersecting all its sides, even when the stem lies in the next tile.
fn draw(pixel: vec2f) -> vec4f {
    var plane: f32 = floor(pixel.x/64.0);
    var intervals: vec2f = vec2f(32.0,24.0);
    var tile: vec2f = floor(pixel)-vec2f(64.0*plane,0.0);
    var lo: vec2f = tile/intervals-vec2f(1.0);
    var hi: vec2f = lo+vec2f(1.0)/intervals;
    var low: vec2f = vec2f(1.0)-abs(lo);
    var high: vec2f = vec2f(1.0)-abs(hi);
    var normL: vec2f = sqrt(low*low+lo*lo);
    var normH: vec2f = sqrt(high*high+hi*hi);
    var eye: vec2f = camera().xy;
    var bits: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane < 3; lane++) {
        var mask: u32 = 0u;
        for (var i: i32 = 0; i < 15; i++) {
            var id: i32 = i32(plane)*45+lane*15+i;
            var a: vec4f = textureLoad(groveTex,vec2i(id%90,id/90),0);
            if (a.z < -1.931 || a.z > 76.0) { continue; }
            var delta: vec2f = a.xy+vec2f(0.0,0.56*a.w)-eye;
            var left: vec2f = delta*low-a.z*lo+normL*(1.037*a.w);
            var right: vec2f = a.z*hi-delta*high+normH*(1.037*a.w);
            if (min(left.x,left.y)>=0.0 && min(right.x,right.y)>=0.0) { mask = mask | (1u << u32(i)); }
        }
        bits[lane] = f32(mask);
    }
    return bits;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
