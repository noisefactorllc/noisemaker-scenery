// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    rift: f32,
    sunHeight: f32,
    dust: f32,
    wind: f32,
    ash: f32,
    unfold: f32,
    upheaval: f32,
    particles: f32,
    focus: f32,
    aperture: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

@group(0) @binding(1) var blockTex: texture_2d<f32>;
@group(0) @binding(2) var boundsTex: texture_2d<f32>;

// Intersect tight group bounds before projecting a ray into each solid.
// Return the entry distance and block index. A negative index means sky.
fn city(eye: vec3f, ray: vec3f, limit: f32) -> vec2f {
    var best: vec2f = vec2f(limit,-1.0);
    var inv: vec3f = vec3f(1.0)/(ray+vec3f(0.0000001));
    for (var g: i32 = 0; g < 16; g++) {
        var lo: vec4f = textureLoad(boundsTex,vec2i(0,g),0);
        var hi: vec4f = textureLoad(boundsTex,vec2i(1,g),0);
        var a: vec3f = (lo.xyz-eye)*inv;
        var b: vec3f = (hi.xyz-eye)*inv;
        var entry: vec3f = min(a,b);
        var leave: vec3f = max(a,b);
        var start: f32 = max(0.0,max(entry.x,max(entry.y,entry.z)));
        if (start >= best.x || start > min(leave.x,min(leave.y,leave.z))) { continue; }
        for (var i: i32 = i32(lo.w); i < i32(hi.w); i++) {
            var p: vec3f = eye-textureLoad(blockTex,vec2i(0,i),0).xyz;
            var u: vec4f = textureLoad(blockTex,vec2i(1,i),0);
            var v: vec4f = textureLoad(blockTex,vec2i(2,i),0);
            var w: vec4f = textureLoad(blockTex,vec2i(3,i),0);
            var o: vec3f = vec3f(dot(u.xyz,p),dot(v.xyz,p),dot(w.xyz,p));
            var d: vec3f = vec3f(dot(u.xyz,ray),dot(v.xyz,ray),dot(w.xyz,ray));
            var size: vec3f = vec3f(u.w,v.w,w.w);
            var reciprocal: vec3f = vec3f(1.0)/(d+vec3f(0.0000001));
            var front: vec3f = -o*reciprocal-size*abs(reciprocal);
            var back: vec3f = -o*reciprocal+size*abs(reciprocal);
            var t: f32 = max(front.x,max(front.y,front.z));
            if (t > 0.001 && t < best.x && t <= min(back.x,min(back.y,back.z))) {
                best = vec2f(t,f32(i));
            }
        }
    }
    return best;
}

// Look back from the disc along the light direction. A snapped frustum
// keeps the shadow grid fixed in world space as the camera passes through.
fn draw(pixel: vec2f) -> vec4f {
    var solar: vec2f = vec2f(0.201,0.113+0.30*uniforms.sunHeight);
    var base: vec2f = (pixel-vec2f(256.0,128.0))*0.125;
    base.x += floor((uniforms.travel-0.5)*576.0)*0.125;
    var eye: vec3f = vec3f(base+solar*128.0,128.0);
    var depth: f32 = 128.0-city(eye,-vec3f(solar,1.0),144.0).x;
    return vec4f(depth,0.0,0.0,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
