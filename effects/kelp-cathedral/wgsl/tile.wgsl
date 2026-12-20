// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    surge: f32,
    altitude: f32,
    sunrays: f32,
    kelpGlow: f32,
    clarity: f32,
    school: f32,
    plankton: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;

// Project a conservative box around each swimmer into a grid of ray
// slopes. Split the mask so each integer survives the float round trip.
fn draw(pixel: vec2f) -> vec4f {
    var aim: vec2f = (pixel-vec2f(60.0,32.0))/40.0;
    var t: f32 = 6.28318530718*fract(uniforms.time);
    var eye: vec2f = vec2f((uniforms.surge-0.5)*1.25+0.18*sin(t),2.05+(uniforms.altitude-0.5)*1.2+0.08*cos(t));
    var lo: u32 = 0u;
    var hi: u32 = 0u;
    for (var i: i32 = 0; i<34; i++) {
        var fish: vec4f = textureLoad(poseTex,vec2i(i,0),0);
        var r: vec2f = abs(eye+aim*fish.z-fish.xy);
        var b: vec2f = vec2f(1.66,1.19)*fish.w+vec2f(0.0126*fish.z);
        if (r.x<b.x && r.y<b.y) {
            if (i<17) { lo |= 1u<<u32(i); }
            else { hi |= 1u<<u32(i-17); }
        }
    }
    return vec4f(f32(lo),f32(hi),0.0,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
