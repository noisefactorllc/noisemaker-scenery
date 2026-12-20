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
    ascend: f32,
    bankAngle: f32,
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
    var g: f32 = floor(pixel.y/4.0);
    var j: f32 = floor(pixel.y)-g*4.0;
    var seed: f32 = hashCell(vec2f(g,17.0));
    var a: f32 = hashCell(vec2f(g,j));
    var b: f32 = hashCell(vec2f(g,j+23.0));
    var c: f32 = hashCell(vec2f(g,j+45.0));
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var key: f32 = a;

    // The next stair replaces the previous one behind the eye.
    var stepZ: f32 = 32.0*fract(g/32.0-fract(uniforms.time))-2.0;
    var u: f32 = g*0.19634954;
    var x: f32 = 3.41*sin(u);
    var y: f32 = stepZ*0.191+0.051*uniforms.ascend*cos(3.0*t+u*3.0);
    var center: vec3f = vec3f(x,y,stepZ*1.14);
    var yaw: f32 = 0.49*cos(u);
    var direction: vec3f = vec3f(uniforms.bankAngle*0.091*sin(u),1.0,0.024*cos(2.0*u+2.0*t));
    var extent: vec3f = vec3f(1.91,0.159,0.721);
    key = 0.0;
    if (j == 1.0) {
        center.y += 0.124;
        center += vec3f(-sin(yaw)*0.649,0.0,-cos(yaw)*0.649);
        extent = vec3f(1.94,0.03,0.063);
        key = 1.0;
    } else if (j > 1.0) {
        var edge: f32 = 2.0*j-5.0;
        var h: f32 = 0.27+1.91*step(0.91,cos(u*8.0));
        center += vec3f(edge*cos(yaw)*1.81,h*0.5,-edge*sin(yaw)*1.81);
        extent = vec3f(0.117,h*0.5,0.117);
        key = 2.0;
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
