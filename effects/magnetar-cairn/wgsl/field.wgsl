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
@group(0) @binding(1) var debrisTex: texture_2d<f32>;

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

// Bin conservative perspective bounds in ray-slope space.
fn draw(pixel: vec2f) -> vec4f {
    var g: i32 = i32(floor(pixel.x/96.0));
    var lo: vec2f = (floor(pixel)-vec2f(f32(g)*96.0+48.0,40.0))*0.03125;
    var hi: vec2f = lo+vec2f(0.03125);
    if (lo.x < -1.499) { lo.x = -99.0; }
    if (hi.x > 1.499) { hi.x = 99.0; }
    if (lo.y < -1.249) { lo.y = -99.0; }
    if (hi.y > 1.249) { hi.y = 99.0; }
    var a: vec2f = sqrt(vec2f(1.0)+lo*lo);
    var b: vec2f = sqrt(vec2f(1.0)+hi*hi);
    var eye: vec3f = camera();
    var mask: vec4f = vec4f(0.0);
    for (var k: i32 = 0; k < 4; k++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j < 24; j++) {
            var i: i32 = g*96+k*24+j;
            var item: vec4f = textureLoad(debrisTex,vec2i(0,i),0);
            if (item.w < 0.001) { continue; }
            var rel: vec3f = item.xyz-eye;
            var r: f32 = 1.56*item.w;
            // Signed distances to the tile's four side planes.
            if (i >= 288) { r = item.w; }
            var below: vec2f = rel.xy-lo*rel.z+r*a;
            var above: vec2f = hi*rel.z-rel.xy+r*b;
            if (min(min(below.x,below.y),min(above.x,above.y)) >= -0.0001) {
                bits = bits | (1u << u32(j));
            }
        }
        mask[k] = f32(bits);
    }
    return mask;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
