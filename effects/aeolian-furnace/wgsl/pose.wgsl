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
    pitch: f32,
    heat: f32,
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
    var g: f32 = floor(pixel.y/19.0);
    var j: f32 = floor(pixel.y)-g*19.0;
    var seed: f32 = hashCell(vec2f(g,17.0));
    var a: f32 = hashCell(vec2f(g,j));
    var b: f32 = hashCell(vec2f(g,j+23.0));
    var c: f32 = hashCell(vec2f(g,j+45.0));
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var key: f32 = a;

    // Swept vanes built from contiguous chords of a rotating curved blade.
    var z: f32 = 8.1+g*3.71;
    var x: f32 = side*(4.1+seed*0.36*z);
    if (g == 0.0) { x = -3.19; }
    var r: f32 = 2.34+1.39*seed;
    var hub: vec3f = vec3f(x,r*1.39+0.46,z);
    var yaw: f32 = 0.0;
    var direction: vec3f = vec3f(0.0,1.0,0.0);
    var center: vec3f = hub;
    var extent: vec3f = r*vec3f(0.139,0.139,0.18);
    key = 2.0;
    if (j < 15.0) {
        var blade: f32 = floor(j/5.0);
        var radial: f32 = (j-5.0*blade)*0.2;
        var spin: f32 = blade*2.0943951+t*(1.0+floor(seed*2.0))+seed*6.28;
        var a0: f32 = spin+0.79*sq(radial);
        var a1: f32 = spin+0.79*sq(radial+0.2);
        var p0: vec3f = radial*vec3f(cos(a0),sin(a0),uniforms.pitch*0.21);
        var p1: vec3f = (radial+0.2)*vec3f(cos(a1),sin(a1),uniforms.pitch*0.21);
        center += 0.5*r*(p0+p1);
        direction = p1-p0;
        extent = r*vec3f((0.074+0.046*uniforms.pitch)*(1.0-0.91*radial),length(direction)*0.56,0.017);
        key = radial;
    } else if (j > 15.0) {
        var theta: f32 = 2.0943951*j;
        var foot: vec3f = vec3f(x+0.86*cos(theta),-0.41,z+0.74*sin(theta)+0.43);
        var support: vec3f = hub+vec3f(0.0,0.0,0.44);
        center = 0.5*(foot+support);
        direction = support-foot;
        extent = vec3f(0.089,0.5*length(direction)+0.13,0.094);
        key = 3.0;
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
