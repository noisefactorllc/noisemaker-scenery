// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    azure: f32,
    dunes: f32,
    breach: f32,
    lift: f32,
    gilt: f32,
    sunburst: f32,
    spindrift: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;

fn lap() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn camera() -> vec3f {
    var t: f32 = lap();
    var sway: f32 = 0.67*sin(2.0*t)+0.12*sin(5.0*t);
    return vec3f(sway+1.358*(uniforms.approach-0.5),1.306+1.06*(uniforms.altitude-0.5)+0.085*sin(3.0*t),0.0);
}

fn daylight() -> vec3f {
    return normalize(vec3f(0.817+0.134*sin(lap()),0.553+0.023*cos(lap()),1.0));
}

// Clip the full box of each chip to both the eye's frustum and the
// sun's orthographic grid. Pack complete membership in exact float words.
fn overlaps(a: vec3f, b: vec3f, lo: vec2f, hi: vec2f, axis: vec3f, light: bool) -> bool {
    if (light) {
        var first: vec2f = a.xz-b.y*axis.xz;
        var last: vec2f = b.xz-a.y*axis.xz;
        return first.x<=hi.x && first.y<=hi.y && last.x>=lo.x && last.y>=lo.y;
    }
    if (b.z<=0.0) { return false; }
    var start: vec2f = lo*max(0.0,a.z);
    var stop: vec2f = lo*b.z;
    var x: vec2f = b.xy*(vec2f(1.0)-abs(lo))-min(start,stop);
    var y: vec2f = max(hi*max(0.0,a.z),hi*b.z)-a.xy*(vec2f(1.0)-abs(hi));
    return min(min(x.x,x.y),min(y.x,y.y))>= -0.00091;
}
fn draw(pixel: vec2f) -> vec4f {
    var address: vec2i = vec2i(floor(pixel));
    var light: bool = address.y>=64;
    var tile: vec2f = vec2f(f32(address.x%80),f32(address.y%64));
    var lo: vec2f = tile/vec2f(40.0,32.0)-vec2f(1.0);
    var hi: vec2f = lo+vec2f(1.0/40.0,1.0/32.0);
    var axis: vec3f = daylight();
    axis = axis/axis.y;
    var eye: vec3f = camera();
    if (light) {
        eye = vec3f(0.0);
        lo = tile-vec2f(40.0,13.0);
        hi = lo+vec2f(1.0);
        if (address.x%80==0) { lo.x = -1000.0; }
        if (address.x%80==79) { hi.x = 1000.0; }
        if (address.y==64) { lo.y = -1000.0; }
        if (address.y==127) { hi.y = 1000.0; }
    }
    var words: vec4f = vec4f(0.0);
    var startGroup: i32 = (address.x/80)*8;
    for (var lane: i32 = 0; lane<4; lane++) {
        var bits: u32 = 0u;
        for (var halfWord: i32 = 0; halfWord<2; halfWord++) {
            var g: i32 = startGroup+2*lane+halfWord;
            if (g>=31) { break; }
            var a: vec3f = textureLoad(boundsTex,vec2i(0,g),0).xyz-eye;
            var b: vec3f = textureLoad(boundsTex,vec2i(1,g),0).xyz-eye;
            if (!overlaps(a,b,lo,hi,axis,light)) { continue; }
            for (var j: i32 = 0; j<12; j++) {
                var i: i32 = g*12+j;
                var p: vec3f = textureLoad(poseTex,vec2i(0,i),0).xyz-eye;
                var u: vec4f = textureLoad(poseTex,vec2i(1,i),0);
                var v: vec4f = textureLoad(poseTex,vec2i(2,i),0);
                var w: vec4f = textureLoad(poseTex,vec2i(3,i),0);
                var extent: vec3f = abs(u.xyz)*u.w+abs(v.xyz)*v.w+abs(w.xyz)*w.w+vec3f(0.002);
                if (overlaps(p-extent,p+extent,lo,hi,axis,light)) { bits = bits | (1u<<u32(12*halfWord+j)); }
            }
        }
        words[lane] = f32(bits);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
