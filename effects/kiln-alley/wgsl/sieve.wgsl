// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    heat: f32,
    glaze: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var latheTex: texture_2d<f32>;

fn turnTime() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn bell(x: f32) -> f32 { return exp(-x*x); }
fn gradeY(z: f32) -> f32 { return 0.117*z; }
fn camera() -> vec3f {
    var t: f32 = turnTime();
    var z: f32 = -0.041+0.79*(uniforms.approach-0.5)+0.071*sin(2.0*t);
    return vec3f(0.503+0.399*(uniforms.travel-0.5),1.213+0.371*(uniforms.altitude-0.5)+gradeY(z),z);
}

fn draw(pixel: vec2f) -> vec4f {
    var lo: vec2f = floor(pixel)/vec2f(64.0,46.0)-vec2f(1.0);
    var hi: vec2f = lo+vec2f(1.0/64.0,1.0/46.0);
    var low: vec2f = vec2f(1.0)-abs(lo);
    var high: vec2f = vec2f(1.0)-abs(hi);
    var words: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane < 4; lane++) {
        var mask: u32 = 0u;
        for (var j: i32 = 0; j < 20; j++) {
            var k: i32 = 20*lane+j;
            var a: vec4f = textureLoad(latheTex,vec2i(0,k),0);
            var b: vec4f = textureLoad(latheTex,vec2i(1,k),0);
            var p: vec3f = a.xyz-camera();
            var r: f32 = 1.1*a.w;
            var n: vec2f = (p.xy+vec2f(r,b.x*1.01))*low-p.z*lo+abs(lo)*r;
            var f: vec2f = p.z*hi-(p.xy-vec2f(r,0.0))*high+abs(hi)*r;
            if (min(min(n.x,n.y),min(f.x,f.y))>=0.0) { mask = mask | (1u<<u32(j)); }
        }
        words[lane] = f32(mask);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
