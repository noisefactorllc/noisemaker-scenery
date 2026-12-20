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
    wind: f32,
    ember: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;

fn sq(a: f32) -> f32 { return a*a; }

fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.823*(uniforms.travel-0.5)+0.127*sin(phase),0.933+0.274*uniforms.altitude+0.21*sq(uniforms.approach),1.071*(uniforms.approach-0.5));
}

// Project the control hull into ray slope coordinates. All stems lean
// into the wind independently, so bounds follow their live endpoints.
fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(pixel.y);
    var eye: vec3f = camera();
    var a: vec4f = textureLoad(poseTex,vec2i(0,i),0);
    var b: vec3f = textureLoad(poseTex,vec2i(1,i),0).xyz-eye;
    var c: vec3f = textureLoad(poseTex,vec2i(2,i),0).xyz-eye;
    var p: vec3f = a.xyz-eye;
    var z: f32 = min(p.z,min(b.z,c.z));
    if (z<0.11) { return vec4f(-100.0,-100.0,100.0,100.0); }
    var l: vec2f = min(min(p.xy/p.z,b.xy/b.z),c.xy/c.z);
    var h: vec2f = max(max(p.xy/p.z,b.xy/b.z),c.xy/c.z);
    var pad: f32 = a.w;
    if (i%4==1) { pad *= 3.37; }
    var extra: vec2f = vec2f(0.0035)+(vec2f(1.0)+max(abs(h),abs(l)))*(pad/max(0.11,z-pad));
    return vec4f(l-extra,h+extra);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
