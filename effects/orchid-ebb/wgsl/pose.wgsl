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
    aperture: f32,
    sway: f32,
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
    var g: f32 = floor(pixel.y/18.0);
    var j: f32 = floor(pixel.y)-g*18.0;
    var seed: f32 = hashCell(vec2f(g,17.0));
    var a: f32 = hashCell(vec2f(g,j));
    var b: f32 = hashCell(vec2f(g,j+23.0));
    var c: f32 = hashCell(vec2f(g,j+45.0));
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var key: f32 = a;

    var z: f32 = 5.17+g*1.93;
    var scale: f32 = 0.54+seed*0.76;
    var foot: vec3f = vec3f(-1.74-0.21*z+2.61*sin(0.58*z),-0.23,z);
    if (g == 0.0) { foot.x = -2.11; scale = 0.87; }
    if (fract(0.5*g) > 0.0) { foot.x = 0.68*z; }
    var yaw: f32 = 0.0;
    var axisY: vec3f = normalize(vec3f(uniforms.sway*0.46*cos(t+z),1.0,-0.23));
    var tip: vec3f = foot+axisY*1.68*scale;
    var direction: vec3f = axisY;
    var center: vec3f = foot+axisY*0.89*scale;
    var extent: vec3f = vec3f(0.061,1.17*scale,0.052);
    key = 2.0;
    if (j > 0.0) {
        var angle: f32 = j*2.39996+seed;
        var spoke: vec3f = vec3f(cos(angle),0.0,sin(angle));
        var flare: f32 = 0.43+uniforms.aperture*1.34+0.21*sin(t*2.0+angle);
        direction = normalize(spoke*flare+axisY+vec3f(0.0,0.0,-0.43));
        yaw = 1.570796-angle;
        extent = vec3f(0.41+0.24*c,0.91+0.53*a,0.074)*scale;
        center = tip+direction*extent.y*0.84;
        key = b;
        if (j >= 10.0) {
            direction = normalize(axisY+spoke*0.36+vec3f(0.0,0.0,-0.36));
            var d: f32 = scale*(0.96+0.16*sin(angle*7.0));
            extent = vec3f(0.014,d*1.12,0.014);
            center = tip+direction*d;
            key = 3.0;
        }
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
