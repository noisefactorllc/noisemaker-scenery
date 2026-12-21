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
@group(0) @binding(1) var grainsTex: texture_2d<f32>;

fn sq(a: f32) -> f32 { return a*a; }

fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.823*(uniforms.travel-0.5)+0.127*sin(phase),0.933+0.274*uniforms.altitude+0.21*sq(uniforms.approach),1.071*(uniforms.approach-0.5));
}


// Bound each kernel and its wind-driven awn in camera slope space.
// The projected convex hull includes the tip even when the rachis folds.
fn draw(pixel: vec2f) -> vec4f {
    var j: i32 = i32(pixel.x)*3;
    var head: i32 = i32(pixel.y);
    var eye: vec3f = camera();
    var root: vec4f = textureLoad(grainsTex,vec2i(j,head),0);
    var a: vec3f = root.xyz-eye;
    var b: vec3f = textureLoad(grainsTex,vec2i(j+1,head),0).xyz-eye;
    var c: vec3f = b;
    if (head<12) { c = textureLoad(grainsTex,vec2i(j+2,head),0).xyz-eye; }
    var z: f32 = min(a.z,min(b.z,c.z));
    var pad: f32 = max(0.00076,root.w);
    if (z<pad+0.004) { return vec4f(-100.0,-100.0,100.0,100.0); }
    var lo: vec2f = min(a.xy/a.z,min(b.xy/b.z,c.xy/c.z));
    var hi: vec2f = max(a.xy/a.z,max(b.xy/b.z,c.xy/c.z));
    var diff: vec2f = (vec2f(1.0)+max(abs(lo),abs(hi)))*(0.0042+pad/(z-pad));
    return vec4f(lo-diff,hi+diff);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
