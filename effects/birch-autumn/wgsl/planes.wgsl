// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    canopy: f32,
    sunbeams: f32,
    leaves: f32,
    mist: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var branchTex: texture_2d<f32>;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 32.0;

fn trail(z: f32) -> f32 {
    var a: f32 = z*TAU/PERIOD_Z;
    return 1.66*sin(a-0.16)-0.691*cos(2.0*a+0.62)+0.236*cos(3.0*a+0.74);
}
fn walker() -> vec3f {
    var z: f32 = PERIOD_Z*fract(uniforms.travel);
    var t: f32 = TAU*fract(uniforms.time);
    var x: f32 = trail(z)+1.18*(uniforms.drift-0.5)+0.045*sin(2.0*t);
    return vec3f(x,1.371+0.051*cos(3.0*t)+0.67*(uniforms.altitude-0.5),z);
}
fn bearing(id: i32) -> bool {
    var s: i32 = id%64;
    if (s<32) { return s==3 || (s>=8 && (s-8)%3>0); }
    return s%8>=3;
}
fn extent(id: i32) -> f32 {
    if (id%64>=32) { return 1.19; }
    return 0.785;
}

// Maximal angular distance from the plane of the branch. Project the
// ellipsoidal support of the canopy on the same plane as its limb.
fn draw(pixel: vec2f) -> vec4f {
    var index: vec2i = vec2i(i32(pixel.x),2*i32(pixel.y));
    var eye: vec3f = walker();
    var a: vec4f = textureLoad(branchTex,index,0)-vec4f(eye,0.0);
    var b: vec4f = textureLoad(branchTex,index+vec2i(0,1),0)-vec4f(eye,0.0);
    var normal: vec3f = cross(a.xyz,b.xyz);
    var stepSize: vec2f = normal.xy/vec2f(20.0,19.8);
    var pad: f32 = dot(abs(stepSize),vec2f(0.501));
    var wide: f32 = length(normal);
    var support: f32 = max((a.w+0.003)*wide/max(0.001,a.z-a.w),(b.w+0.003)*wide/max(0.001,b.z-b.w));
    var id: i32 = index.x+1536*i32(pixel.y);
    var z: f32 = min(a.z-a.w,b.z-b.w);
    if (bearing(id)) {
        var f: f32 = extent(id);
        z = min(z,b.z-f);
        var width: f32 = length(normal*vec3f(1.0,0.56,1.0))*(f+0.003);
        support = max(support,width/max(0.001,b.z-f));
    }
    if (z<0.025) { return vec4f(0.0,0.0,0.0,1.0); }
    return vec4f(stepSize,normal.z,pad+support);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
