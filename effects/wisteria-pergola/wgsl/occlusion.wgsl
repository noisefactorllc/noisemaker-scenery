// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    blossom: f32,
    sunbeams: f32,
    breeze: f32,
    moss: f32,
    petals: f32,
    drift: f32,
    warmth: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var sprigsTex: texture_2d<f32>;
@group(0) @binding(2) var latticeTex: texture_2d<f32>;

fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }

// Only integral row names come through here. Division followed by
// fract can round a row down by one after the walk wraps.

fn walk() -> f32 { return 24.0*fract(uniforms.travel); }

fn bendX(z: f32) -> f32 {
    var a: f32 = z*0.2617993878;
    return 1.117*sin(a)-0.351*cos(2.0*a+0.45);
}

fn camera() -> vec3f {
    var t: f32 = clockPhase();
    return vec3f(bendX(walk())+0.72*(uniforms.drift-0.5)+0.055*sin(t),1.48+0.032*cos(2.0*t),0.0);
}

// Four exact 24-bit candidate sets per tile, two garden rows per
// texel. Open the outer tile edges for extra-wide and portrait lenses.
fn draw(pixel: vec2f) -> vec4f {
    var layer: i32 = i32(pixel.y)/48;
    var tile: vec2f = vec2f(floor(pixel.x)-40.0,floor(pixel.y)-f32(48*layer)-24.0);
    var lo: vec2f = tile*vec2f(0.0625,0.0625)-vec2f(0.0003);
    var hi: vec2f = lo+vec2f(0.0631,0.0631);
    if (tile.x<=-40.0) { lo.x=-256.0; }
    if (tile.x>=39.0) { hi.x=256.0; }
    if (tile.y<=-24.0) { lo.y=-256.0; }
    if (tile.y>=23.0) { hi.y=256.0; }
    var eye: vec3f = camera();
    var a: u32 = 0u;
    var b: u32 = 0u;
    var c: u32 = 0u;
    var d: u32 = 0u;
    for (var j: i32 = 0; j<96; j++) {
        var mid: vec3f = vec3f(0.0);
        var rad: vec3f = vec3f(0.0);
        if (layer<24) {
            var id: i32 = layer*96+j;
            var p: vec4f = textureLoad(sprigsTex,vec2i(0,id),0);
            var q: vec4f = textureLoad(sprigsTex,vec2i(1,id),0);
            mid = p.xyz+vec3f(0.0,0.5*q.y,0.0);
            var tie: f32 = textureLoad(sprigsTex,vec2i(2,id),0).z;
            mid += vec3f(0.5*tie,0.0,0.5*tie*q.z);
            var halfW: f32 = 0.5*(q.x+abs(tie))+abs(q.w)+0.019;
            rad = vec3f(halfW,0.5*abs(q.y),halfW*abs(q.z));
        } else {
            var id: i32 = (layer-24)*96+j;
            mid = textureLoad(latticeTex,vec2i(0,id),0).xyz;
            var u: vec4f = textureLoad(latticeTex,vec2i(1,id),0);
            var v: vec4f = textureLoad(latticeTex,vec2i(2,id),0);
            var w: vec4f = textureLoad(latticeTex,vec2i(3,id),0);
            rad = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w;
        }
        var s: vec3f = mid-eye-rad-vec3f(0.002);
        var t: vec3f = mid-eye+rad+vec3f(0.002);
        if (t.z<=0.0) { continue; }
        var l: vec2f = lo*max(0.0,s.z);
        var h: vec2f = hi*max(0.0,s.z);
        var low: vec2f = min(l,lo*t.z);
        var high: vec2f = max(h,hi*t.z);
        if (t.x<low.x || t.y<low.y || s.x>high.x || s.y>high.y) { continue; }
        var bit: u32 = 1u << u32(j%24);
        if (j<24) { a |= bit; }
        else if (j<48) { b |= bit; }
        else if (j<72) { c |= bit; }
        else { d |= bit; }
    }
    return vec4f(f32(a),f32(b),f32(c),f32(d));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
