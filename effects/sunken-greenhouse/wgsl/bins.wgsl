// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    foliage: f32,
    daylight: f32,
    steam: f32,
    ripple: f32,
    focus: f32,
    motes: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var frondsTex: texture_2d<f32>;

fn season() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var w: f32 = season();
    return vec3f(-1.417+0.846*(uniforms.travel-0.5)+0.137*sin(w*2.0),0.119+uniforms.altitude*0.199,-0.411+1.071*(uniforms.approach-0.5));
}
fn draw(pixel: vec2f) -> vec4f {
    var groupId: i32 = i32(pixel.x)/48;
    var mirror: i32 = i32(pixel.y)/36;
    var eye: vec3f = camera();
    if (mirror>0) { eye.y = -eye.y; }
    var tile: vec2f = floor(pixel)-vec2f(f32(groupId)*48.0,f32(mirror)*36.0);
    var lo: vec2f = tile/vec2f(24.0,18.0)-vec2f(1.0);
    var hi: vec2f = lo+vec2f(1.0/24.0,1.0/18.0);
    var low: vec2f = vec2f(1.0)-abs(lo);
    var high: vec2f = vec2f(1.0)-abs(hi);
    var h: vec2f = sqrt(high*high+hi*hi);
    var l: vec2f = sqrt(low*low+lo*lo);
    var margin: f32 = 0.051*f32(mirror);
    var words: vec4f = vec4f(0.0);
    for (var lane: i32 = 0; lane < 4; lane++) {
        var mask: u32 = 0u;
        for (var j: i32 = 0; j < 20; j++) {
            var k: i32 = 20*lane+j;
            var a: vec4f = textureLoad(frondsTex,vec2i(k,2*groupId),0);
            var b: vec4f = textureLoad(frondsTex,vec2i(k,2*groupId+1),0);
            if (groupId>=12) {
                a.w += margin;
                b.w += margin;
                var u: vec3f = a.xyz-eye;
                var v: vec3f = b.xyz-eye;
                var r0: vec2f = max(u.xy*low-u.z*lo+l*a.w,v.xy*low-v.z*lo+l*b.w);
                var r1: vec2f = max(u.z*hi-u.xy*high+h*a.w,v.z*hi-v.xy*high+h*b.w);
                if (min(min(r0.x,r0.y),min(r1.x,r1.y))> -0.007) { mask = mask | (1u<<u32(j)); }
                continue;
            }
            var start: vec3f = a.xyz-eye;
            var tip: vec3f = start+a.w*vec3f(b.x,b.z-b.w,b.y);
            var control: vec3f = start+0.5*a.w*vec3f(b.x,b.z,b.y);
            var r: vec2f = max(start.xy*low-start.z*lo,tip.xy*low-tip.z*lo);
            var s: vec2f = max(start.z*hi-start.xy*high,tip.z*hi-tip.xy*high);
            r = max(r,control.xy*low-control.z*lo)+l*(a.w*0.17+margin+0.001);
            s = max(s,control.z*hi-control.xy*high)+h*(a.w*0.17+margin+0.001);
            if (min(min(r.x,r.y),min(s.x,s.y))>0.0) { mask = mask | (1u<<u32(j)); }
        }
        words[lane] = f32(mask);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
