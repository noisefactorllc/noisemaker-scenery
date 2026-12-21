// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    spread: f32,
    wind: f32,
    veil: f32,
    resin: f32,
    sunset: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var forksTex: texture_2d<f32>;

fn draw(pixel: vec2f) -> vec4f {
    var group: f32 = floor(pixel.x/128.0);
    var lo: vec2f = (floor(pixel)-vec2f(group*128.0+64.0,40.0))*0.03125;
    var hi: vec2f = lo+vec2f(0.03125);
    var mask: vec4f = vec4f(0.0);
    for (var c: i32 = 0; c < 4; c++) {
        var flags: u32 = 0u;
        for (var j: i32 = 0; j < 24; j++) {
            var i: i32 = i32(group)*96+c*24+j;
            if (i >= 1906) { break; }
            var box: vec4f = textureLoad(forksTex,vec2i(2,i),0);
            if (box.z >= lo.x && box.x < hi.x && box.w >= lo.y && box.y < hi.y) {
                flags = flags | (1u << u32(j));
            }
        }
        mask[c] = f32(flags);
    }
    return mask;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
