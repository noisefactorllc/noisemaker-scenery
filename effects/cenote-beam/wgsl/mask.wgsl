// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    drift: f32,
    altitude: f32,
    sunbeam: f32,
    clarity: f32,
    caustics: f32,
    ripples: f32,
    foliage: f32,
    mist: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var hullTex: texture_2d<f32>;

// One exact bit per root per angular tile, for direct and reflected rays.
fn draw(pixel: vec2f) -> vec4f {
    var layer: i32 = i32(pixel.y)/80;
    var tile: vec2f = vec2f(floor(pixel.x),f32(i32(pixel.y)%80));
    var membership: vec4f = vec4f(0.0);
    for (var k: i32 = 0; k<3; k++) {
        var bits: f32 = 0.0;
        for (var j: i32 = 15; j>=0; j--) {
            var rect: vec4f = textureLoad(hullTex,vec2i(k*16+j,layer),0);
            var gap: vec2f = min(tile-rect.xy,rect.zw-tile);
            bits = 2.0*bits+step(0.0,min(gap.x,gap.y));
        }
        membership[k] = bits;
    }
    return membership;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
