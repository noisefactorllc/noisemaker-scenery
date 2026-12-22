// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    revolve: f32,
    tide: f32,
    basalt: f32,
    rain: f32,
    patina: f32,
    ember: f32,
    storm: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var reefTex: texture_2d<f32>;

fn tauTime() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn camera() -> vec3f {
    var t: f32 = tauTime();
    return vec3f(1.671*(uniforms.travel-0.5)+0.091*cos(2.0*t),0.641+0.417*uniforms.altitude+0.037*sin(2.0*t),1.191*(uniforms.approach-0.5));
}

fn draw(pixel: vec2f) -> vec4f {
    var groupId: i32 = i32(pixel.x)/52;
    var q: vec2f = floor(pixel)-vec2f(52.0*f32(groupId),0.0);
    var lo: vec2f = q/vec2f(26.0,21.0)-vec2f(1.0);
    var hi: vec2f = lo+vec2f(1.0)/vec2f(26.0,21.0);
    var l: vec2f = vec2f(1.0)-abs(lo);
    var h: vec2f = vec2f(1.0)-abs(hi);
    var eye: vec3f = camera();
    var words: vec4f = vec4f(0.0);
    for (var i: i32 = 0; i<4; i++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j<20; j++) {
            var k: i32 = 80*groupId+20*i+j;
            var p: vec3f = textureLoad(reefTex,vec2i(k,0),0).xyz-eye;
            var e: vec3f = textureLoad(reefTex,vec2i(k,2),0).xyz;
            var nearL: vec2f = (p.xy+e.xy)*l-p.z*lo+abs(lo)*e.z;
            var nearR: vec2f = p.z*hi-(p.xy-e.xy)*h+abs(hi)*e.z;
            if (min(min(nearL.x,nearL.y),min(nearR.x,nearR.y))>=-0.001) { bits=bits|(1u<<u32(j)); }
        }
        words[i]=f32(bits);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
