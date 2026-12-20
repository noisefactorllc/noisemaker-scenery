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
    curl: f32,
    pulse: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var boundsTex: texture_2d<f32>;

fn draw(pixel: vec2f) -> vec4f {
    var page: i32 = i32(pixel.x)/40;
    var x: f32 = (pixel.x-f32(page)*40.0-20.0)/14.0;
    var masks: vec4f = vec4f(0.0);
    for (var k: i32 = 0; k<4; k++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j<24; j++) {
            var p: vec4f = textureLoad(boundsTex,vec2i(96*page+24*k+j,i32(pixel.y)),0);
            var radius: f32 = 0.041+abs(p.y)*0.0054;
            if (p.w<0.061) { radius += 0.061; }
            if (abs(p.x-x)<radius) { bits = bits | (1u << u32(j)); }
        }
        masks[k] = f32(bits);
    }
    return masks;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
