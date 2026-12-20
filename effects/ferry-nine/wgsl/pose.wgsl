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
    var g: f32 = floor(pixel.y/12.0);
    var j: f32 = floor(pixel.y)-g*12.0;
    var seed: f32 = hashCell(vec2f(g,17.0));
    var a: f32 = hashCell(vec2f(g,j));
    var b: f32 = hashCell(vec2f(g,j+23.0));
    var c: f32 = hashCell(vec2f(g,j+45.0));
    var side: f32 = 1.0-4.0*fract(g*0.5);
    var key: f32 = a;

    var u: f32 = (g-4.0)*4.8;
    var yaw: f32 = -0.971;
    var direction: vec3f = vec3f(0.0,1.0,0.0);
    var center: vec3f = vec3f(u,6.39,-0.3);
    var extent: vec3f = vec3f(2.41,0.18,2.68);
    if (j >= 1.0) {
        var slope: f32 = clamp(0.039*u,-0.84,0.84);
        var rise: f32 = 0.94+0.0195*sq(min(21.6,abs(u)))+0.11;
        if (abs(u) > 21.6) { slope = 0.0; }
        center.z = -2.79;
        if (j < 3.0) {
            center.y += rise;
            direction = vec3f(0.565,slope,0.825);
            extent = vec3f(0.081,2.42*sqrt(1.0+sq(slope)),0.113);
            if (j == 2.0) { center.z = 2.31; }
            key = 2.0;
        } else if (j < 10.0) {
            var dx: f32 = (j-6.0)*0.68;
            center.x += dx;
            center.y += 0.5*(rise+slope*dx);
            extent = vec3f(0.032,0.5*(rise+slope*dx),0.027);
        } else {
            center.z = -0.3;
            center.y = 6.01;
            center.x += (j-10.5)*2.4;
            extent = vec3f(0.11,0.27,2.74);
            if (g == 8.0 || g == 0.0) {
                center.z = -0.3+(j-10.5)*5.31;
                center.y = 7.62;
                extent = vec3f(0.87,8.46,0.62);
            }
        }
    }
    center = vec3f(0.565*center.x-0.825*center.z,center.y,15.2+0.825*center.x+0.565*center.z);
    if (g > 15.0) {
        // Upper and lower passenger saloons, hull, wheelhouse and mast.
        var k: f32 = g-16.0;
        direction = vec3f(0.0,1.0,0.0);
        yaw = -0.31+0.18*k;
        var drift: f32 = 0.084*sin(3.0*t+k)*uniforms.wave;
        center = vec3f(-6.4+uniforms.traffic*11.9-7.3*k,0.31+drift,13.7+11.67*k);
        extent = vec3f(3.11,0.48,1.09);
        key = 3.0;
        if (j >= 1.0 && j < 5.0) {
            center.y += 0.48+0.36*j;
            extent = vec3f(2.94-0.33*j,0.33,1.01-0.041*j);
            key = 4.0;
            if (fract(j*0.5) < 0.1) {
                extent = vec3f(3.22-0.33*j,0.069,1.11);
                key = 5.0;
            }
        } else if (j >= 5.0) {
            var x: f32 = (j-8.0)*0.56;
            center += vec3f(x*cos(yaw),1.34,-x*sin(yaw)-1.01);
            extent = vec3f(0.031,0.71,0.031);
            if (j == 8.0) { center.z += 1.14; extent.y = 1.61; }
            key = 5.0;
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
