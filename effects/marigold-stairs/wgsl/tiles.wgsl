// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    turquoise: f32,
    sunlight: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;

fn phase() -> f32 { return fract(uniforms.time)*6.28318530718; }
fn camera() -> vec3f {
    var t: f32 = phase();
    return vec3f(-1.111+0.779*(uniforms.travel-0.5),1.277+0.319*(uniforms.altitude-0.5),1.017*(uniforms.approach-0.5)-0.371+0.111*sin(t*2.0));
}

// Tile lists for the real and reflected camera. Orthogonal box extents
// project onto each of the four tile planes separately.
fn draw(pixel: vec2f) -> vec4f {
    var tree: i32 = i32(pixel.x)/80;
    var intervals: vec2f = vec2f(40.0,32.0);
    var reflected: f32 = floor(pixel.y/64.0);
    var eye: vec3f = camera();
    eye.y *= 1.0-2.0*reflected;
    var tile: vec2f = floor(pixel)-vec2f(80.0*f32(tree),64.0*reflected);
    var lo: vec2f = tile/intervals-vec2f(1.0);
    var hi: vec2f = lo+vec2f(1.0)/intervals;
    var low: vec2f = vec2f(1.0)-abs(lo);
    var high: vec2f = vec2f(1.0)-abs(hi);
    var words: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane < 4; lane++) {
        var mask: u32 = 0u;
        for (var j: i32 = 0; j < 20; j++) {
            var k: i32 = 80*tree+20*lane+j;
            var o: vec3f = textureLoad(poseTex,vec2i(0,k),0).xyz-eye;
            var u: vec4f = textureLoad(poseTex,vec2i(1,k),0);
            var v: vec4f = textureLoad(poseTex,vec2i(2,k),0);
            var w: vec4f = textureLoad(poseTex,vec2i(3,k),0);
            var r: vec3f = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w;
            var nearL: vec2f = o.xy*low-o.z*lo+low*r.xy+abs(lo)*r.z;
            var nearR: vec2f = o.z*hi-o.xy*high+high*r.xy+abs(hi)*r.z;
            if (min(min(nearL.x,nearL.y),min(nearR.x,nearR.y))> -0.011) {
                mask = mask | (1u<<u32(j));
            }
        }
        words[lane] = f32(mask);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
