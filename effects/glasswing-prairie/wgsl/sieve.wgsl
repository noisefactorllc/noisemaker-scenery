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
@group(0) @binding(1) var boundsTex: texture_2d<f32>;

// Exact integer masks per slope interval, split into float channels.
fn draw(pixel: vec2f) -> vec4f {
    var row: i32 = i32(pixel.y);
    var group: i32 = row%3;
    var axis: i32 = (row/3)%2;
    var f: f32 = floor(pixel.x);
    var result: vec4f = vec4f(0.0);
    for (var j: i32 = 0; j < 4; j++) {
        var word: u32 = 0u;
        for (var k: i32 = 0; k < 24; k++) {
            var i: i32 = group*96+j*24+k;
            if (i >= 252) { break; }
            var bounds: vec4f = textureLoad(boundsTex,vec2i(row/6,i),0);
            if (f+1.001 >= bounds[axis]*512.0 && f-0.001 <= bounds[axis+2]*512.0) {
                word = word | (1u << u32(k));
            }
        }
        result[j] = f32(word);
    }
    return result;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
