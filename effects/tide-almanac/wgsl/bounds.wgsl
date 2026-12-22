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
@group(0) @binding(1) var poseTex: texture_2d<f32>;

// Forward bound for a ray moving out to sea. Raised cap edges are
// covered by the tilt allowance.
fn draw(pixel: vec2f) -> vec4f {
    var row: i32 = i32(pixel.y);
    var right: f32 = -97.0;
    var top: f32 = -97.0;
    for (var j: i32 = row; j<36; j++) {
        for (var i: i32 = 0; i<56; i++) {
            var h: f32 = textureLoad(poseTex,vec2i(i,j),0).x;
            if (h> -1.71) { right = max(right,f32(i)-26.81); }
            top = max(top,h+0.071);
        }
    }
    return vec4f(right,top,0.0,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
