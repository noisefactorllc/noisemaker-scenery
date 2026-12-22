// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    drift: f32,
    altitude: f32,
    sunbeams: f32,
    mist: f32,
    foliage: f32,
    water: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var bowerTex: texture_2d<f32>;
@group(0) @binding(2) var frondsTex: texture_2d<f32>;

const TAU: f32 = 6.28318530718;
const PERIOD_Z: f32 = 24.0;

fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }

// Gently meandering coastal redwood ravine creek centerline.
fn creekCenterX(pzLin: f32) -> f32 {
    var a: f32 = pzLin * (TAU / PERIOD_Z);
    return 0.72 * sin(a) - 0.28 * cos(2.0 * a + 0.6);
}

fn camera() -> vec3f {
    var t: f32 = TAU*fract(uniforms.time);
    var zScroll: f32 = fract(uniforms.travel)*PERIOD_Z;
    var swayX: f32 = (sat(uniforms.drift)-0.5)*1.45+0.14*sin(t);
    var altY: f32 = 1.27+(sat(uniforms.altitude)-0.5)*0.75+0.04*cos(2.0*t);
    return vec3f(creekCenterX(zScroll)+swayX,altY,zScroll);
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

// Additional pages use one word per rosette. Bound both ends of
// the entire drooping frond, including its wind excursion.
fn blades(pixel: vec2f) -> vec4f {
    var page: i32 = i32(pixel.y)/64-1;
    var slope: vec2f = (pixel-vec2f(64.0,32.0+64.0*f32(page+1)))*vec2f(0.04,0.05);
    var eye: vec3f = camera();
    var word: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane<4; lane++) {
        var g: i32 = 4*page+lane;
        var lo: vec3f = textureLoad(bowerTex,vec2i(0,g),0).xyz-eye;
        var hi: vec3f = textureLoad(bowerTex,vec2i(1,g),0).xyz-eye;
        if (!touches(lo,hi,slope)) { continue; }
        var bits: u32 = 0u;
        for (var j: i32 = 0; j<15; j++) {
            var i: i32 = g*15+j;
            var root: vec4f = textureLoad(frondsTex,vec2i(0,i),0);
            var p: vec3f = root.xyz-eye;
            var u: vec4f = textureLoad(frondsTex,vec2i(1,i),0);
            var v: vec4f = textureLoad(frondsTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(frondsTex,vec2i(3,i),0);
            // In local coordinates the ribbon is a parabola, always
            // above its chord. Project its box along the tile pencil.
            var rise: f32 = w.w*u.w;
            p += w.xyz*rise;
            var r: vec3f = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*rise+vec3f(0.002);
            if (!touches(p-r,p+r,slope)) { continue; }
            var n: vec3f = cross(u.xyz,vec3f(slope,1.0));
            var radius: f32 = abs(dot(n,v.xyz))*v.w+abs(dot(n,w.xyz))*rise;
            radius += dot(abs(n.xy),vec2f(0.021,0.026))*(p.z+r.z)+0.002;
            if (abs(dot(n,p))<=radius) { bits |= 1u << u32(j); }
        }
        word[lane] = f32(bits);
    }
    return word;
}

fn draw(pixel: vec2f) -> vec4f {
    if (pixel.y>=64.0) { return blades(pixel); }
    var slope: vec2f = (pixel-vec2f(64.0,32.0))*vec2f(0.04,0.05);
    var eye: vec3f = camera();
    var closeLo: u32 = 0u;
    var closeHi: u32 = 0u;
    var backLo: u32 = 0u;
    var backHi: u32 = 0u;
    for (var g: i32 = 0; g < 88; g++) {
        var c: vec3f = textureLoad(bowerTex,vec2i(0,g),0).xyz-eye;
        var d: vec3f = textureLoad(bowerTex,vec2i(1,g),0).xyz-eye;
        if (touches(c,d,slope)) {
            var bit: u32 = 1u << u32(g%22);
            if (g < 22) { closeLo |= bit; }
            else if (g < 44) { closeHi |= bit; }
            else if (g < 66) { backLo |= bit; }
            else { backHi |= bit; }
        }
    }
    return vec4f(f32(closeLo),f32(closeHi),f32(backLo),f32(backHi));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
