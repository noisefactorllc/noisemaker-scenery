// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    veil: f32,
    motes: f32,
    focus: f32,
    wind: f32,
    runnel: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var boundsTex: texture_2d<f32>;
@group(0) @binding(2) var bowerTex: texture_2d<f32>;
@group(0) @binding(3) var poseTex: texture_2d<f32>;
@group(0) @binding(4) var frondsTex: texture_2d<f32>;

fn camera() -> vec3f {
    return vec3f(0.791*(uniforms.travel-0.5),0.839+0.37*(uniforms.altitude-0.5),1.37*(uniforms.approach-0.5));
}

// Cull entire families in slope space. The pencil through a tile is bounded
// by its slopes at both depth endpoints. Keep partially overlapping cells.
fn touches(a: vec3f, b: vec3f, center: vec2f) -> bool {
    if (b.z <= 0.0) { return false; }
    var radius: vec2f = vec2f(0.021,0.026);
    var left: vec2f = (center-radius);
    var right: vec2f = (center+radius);
    var lo: vec2f = min(left*a.z,left*b.z);
    var hi: vec2f = max(right*a.z,right*b.z);
    return b.x >= lo.x && b.y >= lo.y && a.x <= hi.x && a.y <= hi.y;
}

// This part of the atlas holds individual members within the visible
// families. Keep all leaves, including both ends of the curved blade.
fn members(pixel: vec2f) -> vec4f {
    var page: i32 = (i32(pixel.y)/64)-1;
    var slope: vec2f = (vec2f(pixel.x,pixel.y-f32(page+1)*64.0)-vec2f(64.0,32.0))*vec2f(0.04,0.05);
    var eye: vec3f = camera();
    var leaf: bool = page>=5;
    var count: i32 = 12;
    if (leaf) { count = 9; page -= 5; }
    var word: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane<4; lane++) {
        var bits: u32 = 0u;
        for (var part: i32 = 0; part<2; part++) {
            var g: i32 = page*8+2*lane+part;
            if (g>=35) { break; }
            var a: vec3f = vec3f(0.0);
            var b: vec3f = vec3f(0.0);
            if (leaf) {
                a = textureLoad(bowerTex,vec2i(0,g),0).xyz-eye;
                b = textureLoad(bowerTex,vec2i(1,g),0).xyz-eye;
            } else {
                a = textureLoad(boundsTex,vec2i(0,g),0).xyz-eye;
                b = textureLoad(boundsTex,vec2i(1,g),0).xyz-eye;
            }
            if (!touches(a,b,slope)) { continue; }
            for (var k: i32 = 0; k<count; k++) {
                var i: i32 = g*count+k;
                var p: vec3f = vec3f(0.0);
                var u: vec4f = vec4f(0.0);
                var v: vec4f = vec4f(0.0);
                var w: vec4f = vec4f(0.0);
                if (leaf) {
                    p = textureLoad(frondsTex,vec2i(0,i),0).xyz-eye;
                    u = textureLoad(frondsTex,vec2i(1,i),0);
                    v = textureLoad(frondsTex,vec2i(2,i),0);
                    w = textureLoad(frondsTex,vec2i(3,i),0);
                } else {
                    p = textureLoad(poseTex,vec2i(0,i),0).xyz-eye;
                    u = textureLoad(poseTex,vec2i(1,i),0);
                    v = textureLoad(poseTex,vec2i(2,i),0);
                    w = textureLoad(poseTex,vec2i(3,i),0);
                }
                var extent: vec3f = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w+vec3f(0.002);
                if (touches(p-extent,p+extent,slope)) { bits = bits | (1u << u32(k+part*count)); }
            }
        }
        word[lane] = f32(bits);
    }
    return word;
}
fn draw(pixel: vec2f) -> vec4f {
    if (pixel.y>=64.0) { return members(pixel); }
    var slope: vec2f = (pixel-vec2f(64.0,32.0))*vec2f(0.04,0.05);
    var eye: vec3f = camera();
    var woodLo: u32 = 0u;
    var woodHi: u32 = 0u;
    var leafLo: u32 = 0u;
    var leafHi: u32 = 0u;
    for (var g: i32 = 0; g < 35; g++) {
        var a: vec3f = textureLoad(boundsTex,vec2i(0,g),0).xyz-eye;
        var b: vec3f = textureLoad(boundsTex,vec2i(1,g),0).xyz-eye;
        if (touches(a,b,slope)) {
            if (g < 18) { woodLo |= (1u << u32(g)); }
            else { woodHi |= (1u << u32(g-18)); }
        }
        if (g < 32) {
            var c: vec3f = textureLoad(bowerTex,vec2i(0,g),0).xyz-eye;
            var d: vec3f = textureLoad(bowerTex,vec2i(1,g),0).xyz-eye;
            if (touches(c,d,slope)) {
                if (g < 16) { leafLo |= (1u << u32(g)); }
                else { leafHi |= (1u << u32(g-16)); }
            }
        }
    }
    return vec4f(f32(woodLo),f32(woodHi),f32(leafLo),f32(leafHi));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
