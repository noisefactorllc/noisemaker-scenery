// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    rain: f32,
    lanterns: f32,
    mist: f32,
    wind: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var stemTex: texture_2d<f32>;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;

fn pathX(z: f32) -> f32 {
    var a: f32 = z*(TAU/PERIOD_Z);
    return 0.807*sin(a+0.21)-0.339*cos(2.0*a+0.32)+0.16*sin(3.0*a-1.13);
}
fn camera(t: f32) -> vec3f {
    var z: f32 = fract(uniforms.time)*PERIOD_Z+1.46*(uniforms.approach-0.5);
    var bob: f32 = 0.026*sin(4.0*t);
    return vec3f(pathX(z)+0.63*(uniforms.travel-0.5),1.473+0.37*(uniforms.altitude-0.5)+bob,z);
}
// Every ray through the centreline lies in the plane of the cane and
// the camera. Expand that plane by the radius at the nearest possible
// depth, then by the support of a whole tile in the plane normal.
fn draw(pixel: vec2f) -> vec4f {
    var id: i32 = i32(pixel.x);
    var eye: vec3f = camera(TAU*fract(uniforms.time));
    if (pixel.y>1.0) { eye.y = -eye.y; }
    var a: vec4f = textureLoad(stemTex,vec2i(id,0),0)-vec4f(eye,0.0);
    var b: vec4f = textureLoad(stemTex,vec2i(id,1),0)-vec4f(eye,0.0);
    var z: f32 = min(a.z-a.w,b.z-b.w);
    if (z<0.025) { return vec4f(0.0,0.0,0.0,1.0); }
    var normal: vec3f = cross(a.xyz,b.xyz);
    var stepSize: vec2f = normal.xy/vec2f(22.5,21.6);
    var pad: f32 = dot(abs(stepSize),vec2f(0.501));
    var width: f32 = (max(a.w,b.w)+0.003)*length(normal)/z;
    return vec4f(stepSize,normal.z,pad+width);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
