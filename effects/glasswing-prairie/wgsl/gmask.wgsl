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
    gust: f32,
    furl: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var grangeTex: texture_2d<f32>;

// Each channel stores an exact mask for a run of windblown culms.
fn draw(pixel: vec2f) -> vec4f {
    var line: i32 = i32(pixel.y);
    var x: f32 = floor(pixel.x);
    var bits: vec4f = vec4f(0.0);
    for (var j: i32 = 0; j < 4; j++) {
        var mask: u32 = 0u;
        for (var k: i32 = 0; k < 12; k++) {
            var b: vec4f = textureLoad(grangeTex,vec2i(12*j+k,line),0);
            if (x+1.001 >= b.x*128.0 && x-0.001 <= b.y*128.0) {
                mask = mask | (1u << u32(2*k));
            }
            if (x+1.001 >= b.z*128.0 && x-0.001 <= b.w*128.0) {
                mask = mask | (2u << u32(2*k));
            }
        }
        bits[j] = f32(mask);
    }
    return bits;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
