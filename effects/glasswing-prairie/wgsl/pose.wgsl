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
    gust: f32,
    furl: f32,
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

    var z: f32 = 2.56+g*0.761;
    var x: f32 = (seed-0.5)*z*1.49;
    if (g == 0.0) { x = 0.91; }
    var sway: f32 = uniforms.gust*0.44*sin(t*2.0+0.47*z)+0.16;
    var stem: vec3f = vec3f(sway,1.0,0.12);
    var foot: vec3f = vec3f(x,-0.13,z);
    var h: f32 = 1.17+1.16*hashCell(vec2f(g,31.1));
    var center: vec3f = foot+stem*h*0.5;
    var direction: vec3f = stem;
    var extent: vec3f = vec3f(0.022,h*length(stem)*0.56,0.022);
    var yaw: f32 = seed-0.48;
    key = 2.0;
    if (j > 0.0 && j < 5.0) {
        var wing: f32 = 1.0-4.0*fract(j*0.5);
        var u: f32 = wing*(0.33+0.86*uniforms.furl+0.41*a);
        direction = normalize(vec3f(u+sway,1.62-0.41*j,0.71*(c-0.5)));
        extent = vec3f(0.13+0.11*b,0.32+0.19*a,0.023);
        center = foot+stem*h+direction*extent.y*0.83;
        key = a;
    } else if (j >= 5.0) {
        direction = normalize(stem+vec3f(a-0.5,0.0,c-0.5));
        center = foot+stem*h*(0.71+j*0.033);
        extent = vec3f(0.048,0.091,0.039);
        key = 1.5;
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
