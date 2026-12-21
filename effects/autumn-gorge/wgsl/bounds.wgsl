// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    rapids: f32,
    maple: f32,
    mist: f32,
    sunbeams: f32,
    leaves: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var branchTex: texture_2d<f32>;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 36.0;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }

fn gorgeX(z: f32) -> f32 {
    var a: f32 = z*TAU/PERIOD_Z;
    return 0.71*sin(a)-0.36*cos(2.0*a+0.35)+0.13*cos(4.0*a);
}

fn boat() -> vec3f {
    var z: f32 = fract(uniforms.travel)*PERIOD_Z;
    var t: f32 = TAU*fract(uniforms.time);
    return vec3f(gorgeX(z)+1.15*(sat(uniforms.drift)-0.5)+0.091*sin(t),1.08+0.045*cos(2.0*t),z);
}
// Bound the entire limb including the leaf cluster at its tip.
fn projectBox(p: vec3f, r: f32) -> vec2f {
    var q: vec2f = p.xy+vec2f(r);
    var ratio: vec2f = q/max(vec2f(0.025),vec2f(p.z)-sign(q)*r);
    return clamp(ratio*vec2f(0.3125,0.45)+vec2f(0.5),vec2f(0.0),vec2f(0.99999));
}
fn draw(pixel: vec2f) -> vec4f {
    var id: i32 = i32(pixel.x);
    var eye: vec3f = boat();
    var a: vec4f = textureLoad(branchTex,vec2i(id,0),0)-vec4f(eye,0.0);
    var b: vec4f = textureLoad(branchTex,vec2i(id,1),0)-vec4f(eye,0.0);
    if (id%64>=32 || id%64==3) { b.w = 0.674; }
    if (max(a.z+a.w,b.z+b.w)<0.0) { return vec4f(72.0,48.0,-1.0,-1.0); }
    var pad: f32 = 0.012;
    var lo: vec2f = min(projectBox(a.xyz,-a.w-pad),projectBox(b.xyz,-b.w-pad));
    var hi: vec2f = max(projectBox(a.xyz,a.w+pad),projectBox(b.xyz,b.w+pad));
    // At a crossing of the near plane, project the entire box. The
    // closest endpoint alone need not be the extremum in either axis.
    if (min(a.z-a.w,b.z-b.w)<0.04) {
        var mn: vec2f = min(a.xy-vec2f(a.w+pad),b.xy-vec2f(b.w+pad));
        var mx: vec2f = max(a.xy+vec2f(a.w+pad),b.xy+vec2f(b.w+pad));
        var farZ: f32 = max(a.z+a.w,b.z+b.w)+pad;
        lo = projectBox(vec3f(mn,farZ),0.0)*step(vec2f(0.0),mn);
        hi = mix(projectBox(vec3f(mx,farZ),0.0),vec2f(0.99999),step(vec2f(0.0),mx));
    }
    return floor(vec4f(lo,hi)*vec4f(72.0,48.0,72.0,48.0));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
