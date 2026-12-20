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
    curl: f32,
    pulse: f32,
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
    var g: f32 = floor(pixel.y/20.0);
    var j: f32 = floor(pixel.y)-g*20.0;
    var seed: f32 = hashCell(vec2f(g,17.0));
    var a: f32 = hashCell(vec2f(g,j));
    var b: f32 = hashCell(vec2f(g,j+23.0));
    var c: f32 = hashCell(vec2f(g,j+45.0));
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var key: f32 = a;

    // Tufts pass the observer and regrow beyond the blue extinction length.
    var z: f32 = 36.0*fract((g+0.27*seed)/14.0-fract(uniforms.time))-3.0;
    var phase: f32 = z*0.1745329252+t;
    var x: f32 = side*(1.8+1.41*seed)+0.76*sin(2.0*phase);
    var angle: f32 = floor(j*0.25)*2.39+g;
    var u: f32 = fract(j*0.25);

    var size: f32 = 1.31+1.61*hashCell(vec2f(g,floor(j*0.25)));
    var yaw: f32 = 0.0;
    // Neighbouring sections share the end of the same bending curve.
    var bend: f32 = angle+t*2.0+3.61*u;
    var radius: f32 = (0.012+0.022*seed)*(1.0-smoothstep(26.0,33.0,z));
    var dx: f32 = uniforms.curl*0.46*sin(bend);
    var dz: f32 = uniforms.curl*0.31*cos(bend);
    var start: vec3f = vec3f(x+0.81*cos(angle)+dx,5.86-u*(size+1.11),z+0.86*sin(angle)+dz);
    var direction: vec3f = vec3f(uniforms.curl*0.46*sin(bend+0.9025)-dx,-0.25*(size+1.11),uniforms.curl*0.31*cos(bend+0.9025)-dz);
    var center: vec3f = start+0.5*direction;
    var extent: vec3f = vec3f(max(0.002,radius),length(direction)*0.58,max(0.002,radius));
    key = u;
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
