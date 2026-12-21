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
    spread: f32,
    twist: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var boundsTex: texture_2d<f32>;

fn camera() -> vec3f {
    var phase: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.28*sin(phase)+0.69*(uniforms.travel-0.5),1.07+0.53*uniforms.altitude,1.11*(uniforms.approach-0.5));
}

// Conservative azimuth and elevation intervals in x/(abs(x)+z), y/(abs(y)+z).
fn draw(pixel: vec2f) -> vec4f {
    var size: vec2f = vec2f(48.0,36.0);
    var l: vec2f = floor(pixel)/size-vec2f(1.0);
    var h: vec2f = l+vec2f(1.0)/size;
    var eye: vec3f = camera();
    var words: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane < 4; lane++) {
        var mask: u32 = 0u;
        for (var j: i32 = 0; j < 15; j++) {
            var g: i32 = lane*15+j;
            var lo: vec3f = textureLoad(boundsTex,vec2i(0,g),0).xyz-eye;
            var hi: vec3f = textureLoad(boundsTex,vec2i(1,g),0).xyz-eye;
            var nearL: vec2f = hi.xy*(vec2f(1.0)-abs(l))-min(l*lo.z,l*hi.z);
            var nearR: vec2f = max(h*lo.z,h*hi.z)-lo.xy*(vec2f(1.0)-abs(h));
            if (hi.z>0.0 && min(min(nearL.x,nearL.y),min(nearR.x,nearR.y)) > -0.009) {
                mask = mask | (1u<<u32(j));
            }
        }
        words[lane] = f32(mask);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
