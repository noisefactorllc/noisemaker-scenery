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
    shutter: f32,
    lamps: f32,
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
    var g: f32 = floor(pixel.y/9.0);
    var j: f32 = floor(pixel.y)-g*9.0;
    var seed: f32 = hashCell(vec2f(g,17.0));
    var a: f32 = hashCell(vec2f(g,j));
    var b: f32 = hashCell(vec2f(g,j+23.0));
    var c: f32 = hashCell(vec2f(g,j+45.0));
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var key: f32 = a;

    // Walled lane and stepped hilltop citadel. Keep the stair clear.
    var row: f32 = floor(g*0.5);
    var z: f32 = 3.1+row*4.4;
    var x: f32 = side*(4.82+seed*3.6)+1.54*sin(z*0.24);
    var h: f32 = 2.68+row*0.79+3.21*seed;
    if (side < 0.0 && row > 0.0) { x -= row*1.86; h *= 0.92; }
    if (row > 6.0) { x = 5.0+side*(row-6.0)*3.61; h = 9.34+8.7*seed; }
    var yaw: f32 = 0.17*(seed-0.5);
    var direction: vec3f = vec3f(0.0,1.0,0.0);
    var center: vec3f = vec3f(x,h*0.5-0.53,z);
    var extent: vec3f = vec3f(2.84,h*0.5+0.51,2.32);
    key = seed;
    if (j == 1.0) {
        center = vec3f(x-side*2.03,0.64*h,z-1.24);
        extent = vec3f(0.94,h*0.69,1.37);
    } else if (j == 2.0) {
        center = vec3f(x+side*3.37,0.0,z+1.7);
        extent = vec3f(2.7,1.37*h,2.19);
    } else if (j == 3.0) {
        center = vec3f(x,h-0.21,z);
        extent = vec3f(2.98,0.11,2.51);
    } else if (j == 4.0) {
        center = vec3f(x-side*2.68,h*0.46,z-1.17);
        extent = vec3f(1.24,0.065,1.89);
        direction = vec3f(-side*0.31,1.0,0.08);
        key = 2.0+a;
    } else if (j > 4.0) {
        center = vec3f(x-2.37+(j-5.0)*1.53,h,z-2.16);
        extent = vec3f(0.21,0.32,0.17);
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
