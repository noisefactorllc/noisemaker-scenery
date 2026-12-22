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
    heave: f32,
    wash: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var arcTex: texture_2d<f32>;

fn phaseAngle() -> f32 { return fract(uniforms.time)*6.28318530718; }

fn camera() -> vec3f {
    var t: f32 = phaseAngle();
    return vec3f(1.61*(uniforms.travel-0.05)+0.107*sin(t),2.271+0.681*(uniforms.altitude-0.37)+0.051*sin(3.0*t),2.371*(uniforms.approach-0.5));
}

// Project each complete flight strand for tile rejection. Keep the
// perspective scale at each drop's depth and pad for focus blur.
fn draw(pixel: vec2f) -> vec4f {
    var j: i32 = i32(pixel.x);
    var eye: vec3f = camera();
    var lo: vec2f = vec2f(3.0);
    var hi: vec2f = vec2f(-3.0);
    for (var i: i32 = 0; i<32; i++) {
        var drop: vec4f = textureLoad(arcTex,vec2i(i,j),0);
        if (drop.w<=0.00001) { continue; }
        var rel: vec3f = drop.xyz-eye;
        var centre: vec2f = rel.xy/rel.z;
        var reach: f32 = length(rel);
        var focal: f32 = 7.0*uniforms.focus+1.811;
        var blur: f32 = 0.0021*max(focal,abs(reach-focal));
        var pad: f32 = drop.w+blur+0.691*reach/min(uniforms.resolution.y,uniforms.resolution.x*1.19);
        var size: vec2f = (vec2f(1.0)+abs(centre))*pad/max(0.00001,rel.z-pad)+vec2f(0.0001);
        lo = min(lo,centre-size);
        hi = max(hi,centre+size);
    }
    return vec4f(lo,hi);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
