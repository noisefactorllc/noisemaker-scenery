// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    erosion: f32,
    vents: f32,
    current: f32,
    plumes: f32,
    sunlight: f32,
    focus: f32,
    snow: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var faunaTex: texture_2d<f32>;

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn camera() -> vec3f {
    var t: f32 = tau();
    var z: f32 = 3.091*uniforms.approach-0.49;
    var x: f32 = 0.964*(uniforms.travel-0.29)+0.137*sin(2.0*t)-0.101*z;
    return vec3f(x,0.931+0.672*uniforms.altitude+0.057*sin(3.0*t),z);
}
fn draw(pixel: vec2f) -> vec4f {
    var page: i32 = i32(floor(pixel.x/96.0));
    var lo: vec2f = (floor(pixel)-vec2f(96.0*f32(page)+48.0,40.0))*0.03125;
    var hi: vec2f = lo+vec2f(0.03125);
    if (lo.x < -1.499) { lo.x = -99.0; }
    if (hi.x > 1.499) { hi.x = 99.0; }
    if (lo.y < -1.249) { lo.y = -99.0; }
    if (hi.y > 1.249) { hi.y = 99.0; }
    var a: vec2f = sqrt(vec2f(1.0)+lo*lo);
    var b: vec2f = sqrt(vec2f(1.0)+hi*hi);
    var bins: vec4f = vec4f(0.0);
    var eye: vec3f = camera();
    for (var k: i32 = 0; k < 4; k++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j < 24; j++) {
            var i: i32 = page*96+k*24+j;
            var root: vec4f = textureLoad(faunaTex,vec2i(0,i),0);
            var r: vec3f = root.xyz-eye;
            var s: vec3f = textureLoad(faunaTex,vec2i(1,i),0).xyz-eye;
            var width: f32 = 1.36*root.w;
            if (i < 192) { width = root.w*9.12; }
            var below: vec2f = max(r.xy-lo*r.z,s.xy-lo*s.z)+a*width;
            var above: vec2f = max(hi*r.z-r.xy,hi*s.z-s.xy)+b*width;
            if (min(min(below.x,below.y),min(above.x,above.y)) >= -0.0001) {
                bits = bits | (1u << u32(j));
            }
        }
        bins[k] = f32(bits);
    }
    return bins;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
