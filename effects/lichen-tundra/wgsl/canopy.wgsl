// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    aurora: f32,
    lichen: f32,
    foliage: f32,
    ripples: f32,
    stars: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var stemsTex: texture_2d<f32>;

// Min/max of all possible stems at each depth plane, including
// the horizontal neighbours reached by the longest bent sedges.
fn draw(pixel: vec2f) -> vec4f {
    var a: vec2i = vec2i(pixel);
    var lo: f32 = 100.0;
    var hi: f32 = -9.0;
    for (var i: i32 = -3; i<=3; i++) {
        var q: vec2i = vec2i(clamp(a.x+i,0,511),a.y);
        var f: vec4f = textureLoad(stemsTex,q,0);
        if (f.x<0.0) { continue; }
        var h: f32 = 0.013+0.023*f.z;
        if (f.w>2.5) { h = 0.019+0.073*f.z*f.z; }
        lo = min(lo,f.x);
        hi = max(hi,f.x+h);
    }
    return vec4f(lo,hi,0.0,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
