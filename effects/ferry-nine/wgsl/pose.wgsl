// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    motes: f32,
    focus: f32,
    traffic: f32,
    wave: f32,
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

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }
fn sq(a: f32) -> f32 { return a*a; }
fn turn(p: vec2f, a: f32) -> vec2f {
    return p*cos(a)+vec2f(-p.y,p.x)*sin(a);
}

// Store the local frame and the surface key once per solid.
fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var g: f32 = floor(pixel.y/11.0);
    var j: f32 = floor(pixel.y)-g*11.0;
    var seed: f32 = hashCell(vec2f(g,17.0));
    var a: f32 = hashCell(vec2f(g,j));
    var b: f32 = hashCell(vec2f(g,j+23.0));
    var c: f32 = hashCell(vec2f(g,j+45.0));
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var key: f32 = a;

    var row: f32 = floor(g*0.5);
    var angle: f32 = j*2.39996+seed*6.28;
    var direction: vec3f = vec3f(0.0,1.0,0.0);
    var yaw: f32 = angle;
    var extent: vec3f = vec3f(1.0);
    var center: vec3f = vec3f(0.0);
    var x: f32 = (g-11.5)*3.18;
    var z: f32 = 16.2+0.37*x;
    center = vec3f(x,4.37,z);
    extent = vec3f(1.71,0.36,2.5);
    yaw = -0.354;
    if (j >= 1.0) {
    var u: f32 = x+0.35*(j-6.0);
    var left: f32 = 0.029*sq(min(abs(x-1.59),14.0));
    var rightY: f32 = 0.029*sq(min(abs(x+1.59),14.0));
    var rise: f32 = (rightY-left)/3.18;
    var mid: f32 = 0.5*(left+rightY)+1.13+0.11*uniforms.wave;
    var h: f32 = mid+(u-x)*rise;
    center = vec3f(u,4.51+0.5*h,z-2.28+0.37*(u-x));
    extent = vec3f(0.038,h*0.5,0.046);
    if (j == 1.0) {
    extent = vec3f(0.11,1.61*sqrt(1.1369+rise*rise),0.092);
    center = vec3f(x,4.51+mid,z-2.28);
    direction = vec3f(1.0,rise,0.37);
    key = 2.0;
    }
    }
    if (j == 2.0 && (g == 8.0 || g == 15.0)) {
    center = vec3f(x,5.87,z);
    extent = vec3f(0.53,7.0,2.49);
    }

    var axis: vec3f = normalize(direction);
    var right: vec3f = normalize(cross(axis,vec3f(sin(yaw),0.0,cos(yaw))));
    var front: vec3f = cross(right,axis);
    if (pixel.x < 1.0) { return vec4f(center,key); }
    if (pixel.x < 2.0) { return vec4f(right,extent.x); }
    if (pixel.x < 3.0) { return vec4f(axis,extent.y); }
    return vec4f(front,extent.z);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
