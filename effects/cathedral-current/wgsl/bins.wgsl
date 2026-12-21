// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    pulse: f32,
    tide: f32,
    radiance: f32,
    sunlight: f32,
    coral: f32,
    particles: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var branchTex: texture_2d<f32>;

// Intersect separate row and column masks in the two consumers.
// A capsule touching a tile must overlap both projected intervals.
fn draw(pixel: vec2f) -> vec4f {
    var row: i32 = i32(pixel.x);
    var horizontal: bool = pixel.y>128.0;
    var axis: f32 = (pixel.y-92.0)/111.0;
    if (horizontal) { axis = (pixel.y-320.0)/55.5; }
    var field: vec4f = vec4f(0.0);
    var aa: f32 = 0.00872;
    if (horizontal) { aa = 0.0132; }
    for (var k: i32 = 0; k<3; k++) {
        var mask: u32 = 0u;
        for (var j: i32 = 0; j<21; j++) {
            var node: i32 = 1+k*21+j;
            var a: vec4f = textureLoad(branchTex,vec2i(node/2,row),0);
            var b: vec4f = textureLoad(branchTex,vec2i(node,row),0);
            var r: f32 = max(a.w,b.w*(1.0+0.691*step(32.0,f32(node))));
            var span: vec2f = vec2f(a.y,b.y);
            if (horizontal) { span = vec2f(a.x,b.x); }
            if (axis+aa<min(span.x,span.y)-r || axis-aa>max(span.x,span.y)+r) { continue; }
            mask = mask | (1u<<u32(j));
        }
        field[k] = f32(mask);
    }
    return field;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
