// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunlight: f32,
    flowers: f32,
    wind: f32,
    clouds: f32,
    chop: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var townTex: texture_2d<f32>;

fn wave() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = wave();
    return vec3f(0.791*(uniforms.travel-0.5)+0.121*sin(2.0*t),1.761+0.41*(uniforms.altitude-0.5)-0.17*(uniforms.approach-0.5),1.57*(uniforms.approach-0.5)-0.621);
}
fn sunshine() -> vec3f { return normalize(vec3f(-0.871,0.713,-0.239)); }

// Project the bounding boxes along sunlight. The wall, staircase and
// lower village share the same caster list in this orthographic frame.
fn draw(pixel: vec2f) -> vec4f {
    var page: i32 = i32(pixel.x)/96;
    var q: vec2f = floor(pixel)-vec2f(96.0*f32(page),0.0);
    var lo: vec2f = q*vec2f(0.25,0.5)-vec2f(14.0,7.0);
    var hi: vec2f = lo+vec2f(0.25,0.5);
    var l: vec2f = sunshine().yz/sunshine().x;
    var words: vec4f = vec4f(0.0);
    for (var i: i32 = 0; i<4; i++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j<20; j++) {
            var k: i32 = 80*page+20*i+j;
            var p: vec3f = textureLoad(townTex,vec2i(k,0),0).xyz+camera();
            var e: vec3f = textureLoad(townTex,vec2i(k,1),0).xyz;
            var mid: vec2f = p.yz-p.x*l;
            var radius: vec2f = e.yz+e.x*abs(l)+vec2f(0.011);
            var dist: vec2f = min(mid+radius-lo,hi-mid+radius);
            if (min(dist.x,dist.y)>0.0) { bits=bits|(1u<<u32(j)); }
        }
        words[i] = f32(bits);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
