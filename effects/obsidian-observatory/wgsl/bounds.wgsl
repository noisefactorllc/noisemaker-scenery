// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    orbit: f32,
    track: f32,
    altitude: f32,
    starlight: f32,
    lamps: f32,
    brass: f32,
    polish: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;

const PI: f32 = 3.14159265359;
const TAU: f32 = 6.28318530718;

fn clockPhase() -> f32 { return TAU*fract(uniforms.time); }

fn radial(az: f32) -> vec3f { return vec3f(sin(az),0.0,cos(az)); }

// Both the wall lining and the furniture use the same wrapped bay index.

fn camera() -> vec3f {
    var ang: f32 = 0.74*(uniforms.orbit-0.5);
    return -6.52*radial(-ang)+vec3f(0.0,2.29+0.83*(uniforms.altitude-0.5)+0.051*sin(clockPhase()),0.0);
}

fn ahead(eye: vec3f) -> vec3f {
    return normalize(vec3f(0.0,3.294+0.24*(uniforms.altitude-0.5),0.0)-eye);
}

// Project a conservative box into the view and the floor mirror.
fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(pixel.y);
    var c: vec4f = textureLoad(poseTex,vec2i(0,i),0);
    if (pixel.x<1.0) { return c; }
    var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
    var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
    var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
    var r: vec3f = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w+vec3f(0.0001);
    if (pixel.x<2.0) { return vec4f(r,0.0); }
    var eye: vec3f = camera();
    var fwd: vec3f = ahead(eye);
    var right: vec3f = normalize(vec3f(fwd.z,0.0,-fwd.x));
    var up: vec3f = cross(fwd,right);
    if (pixel.x<4.0) {
        if (pixel.x>3.0) { c.y = -c.y; }
        var p: vec3f = c.xyz-eye;
        return vec4f(dot(p,right),dot(p,up),dot(p,fwd),0.0);
    }
    return vec4f(dot(abs(right),r),dot(abs(up),r),dot(abs(fwd),r),0.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
