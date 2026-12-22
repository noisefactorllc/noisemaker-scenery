// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    neon: f32,
    windows: f32,
    vapor: f32,
    traffic: f32,
    rain: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var blocksTex: texture_2d<f32>;

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tau();
    return vec3f(1.397*(uniforms.travel-0.5)+0.143*sin(2.0*t),1.921+1.064*uniforms.altitude+0.079*sin(t),1.217*(uniforms.approach-0.5));
}

// Each word holds a conservative list of facades for a horizontal fan of rays.
fn draw(pixel: vec2f) -> vec4f {
    var left: f32 = (floor(pixel.x)-256.0)/192.0;
    var right: f32 = left+1.0/192.0;
    if (pixel.x < 1.0) { left = -20.0; }
    if (pixel.x > 511.0) { right = 20.0; }
    var eye: vec3f = camera();
    var mask: vec4f = vec4f(0.0);
    var page: i32 = i32(pixel.y);
    for (var k: i32 = 0; k < 4; k++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j < 24; j++) {
            var i: i32 = page*96+k*24+j;
            var box: vec4f = textureLoad(blocksTex,vec2i(0,i),0);
            var q: vec2f = box.xy-eye.xz;
            if (q.x+box.z < left*q.y-abs(left)*box.w-0.021*q.y) { continue; }
            if (q.x-box.z > right*q.y+abs(right)*box.w+0.021*q.y) { continue; }
            bits = bits | (1u << u32(j));
        }
        mask[k] = f32(bits);
    }
    return mask;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
