// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    wind: f32,
    lamps: f32,
    wetness: f32,
    twilight: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var loomTex: texture_2d<f32>;

fn camera() -> vec3f {
    var t: f32 = 6.28318531*fract(uniforms.time);
    return vec3f(0.16*(uniforms.travel-0.5)+0.071*sin(2.0*t),1.46+0.33*(uniforms.altitude-0.5)+0.038*sin(3.0*t),0.681*(uniforms.approach-0.5)-0.521);
}

fn draw(pixel: vec2f) -> vec4f {
    var k: i32 = i32(floor(pixel.x));
    var y: i32 = i32(floor(pixel.y));
    var sheet: i32 = y/6;
    var row: i32 = y-sheet*6;
    var eye: vec3f = camera();
    var lo: vec2f = vec2f(99.0);
    var hi: vec2f = vec2f(-99.0);
    for (var i: i32 = 0; i < 5; i++) {
        for (var j: i32 = 0; j < 5; j++) {
            var p: vec3f = textureLoad(loomTex,vec2i(4*k+i,25*sheet+4*row+j),0).xyz-eye;
            var h: vec2f = p.xy/p.z;
            lo = min(lo,h);
            hi = max(hi,h);
        }
    }
    return vec4f(lo,hi);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
