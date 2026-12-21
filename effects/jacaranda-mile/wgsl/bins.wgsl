// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    flowers: f32,
    breeze: f32,
    sunlight: f32,
    petals: f32,
    wetness: f32,
    lamps: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var woodTex: texture_2d<f32>;

fn season() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn street(z: f32) -> f32 {
    var a: f32 = 6.28318530718 * fract(z / 40.0);
    return 0.78 * sin(a - 0.17) + 0.14 * cos(a * 2.0 + 1.271);
}

fn camera() -> vec3f {
    var z: f32 = 40.0*fract(uniforms.travel);
    return vec3f(street(z)-0.711+1.291*(uniforms.approach-0.5),0.974+0.966*uniforms.altitude+0.039*sin(4.0*season()),z);
}
fn draw(pixel: vec2f) -> vec4f {
    var tree: i32 = i32(pixel.x)/56;
    var intervals: vec2f = vec2f(28.0,23.0);
    var mirrorEye: f32 = step(46.0,pixel.y);
    var tile: vec2f = floor(pixel)-vec2f(56.0*f32(tree),46.0*mirrorEye);
    var dy: f32 = 2.0*camera().y*mirrorEye;
    var lo: vec2f = tile/intervals-vec2f(1.0);
    var hi: vec2f = lo+vec2f(1.0)/intervals;
    var low: vec2f = vec2f(1.0)-abs(lo);
    var high: vec2f = vec2f(1.0)-abs(hi);
    var h: vec2f = sqrt(high*high+hi*hi);
    var l: vec2f = sqrt(low*low+lo*lo);
    var words: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane < 4; lane++) {
        var mask: u32 = 0u;
        for (var j: i32 = 0; j < 24; j++) {
            var k: i32 = 24*lane+j;
            var a: vec4f = textureLoad(woodTex,vec2i(k,2*tree),0);
            var b: vec4f = textureLoad(woodTex,vec2i(k,2*tree+1),0);
            a.y += dy;
            b.y += dy;
            if (k>=44 && k<90) { b.w *= 0.73+0.391*uniforms.flowers; }
            if (max(a.z+a.w,b.z+b.w)<0.0 || min(a.z-a.w,b.z-b.w)>64.0) { continue; }
            var nearL: vec2f = max(a.xy*low-a.z*lo+l*a.w,b.xy*low-b.z*lo+l*b.w);
            var nearR: vec2f = max(a.z*hi-a.xy*high+h*a.w,b.z*hi-b.xy*high+h*b.w);
            if (min(min(nearL.x,nearL.y),min(nearR.x,nearR.y))> -0.021) {
                mask = mask | (1u<<u32(j));
            }
        }
        words[lane] = f32(mask);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
