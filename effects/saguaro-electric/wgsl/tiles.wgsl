// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sunset: f32,
    lightning: f32,
    rain: f32,
    spines: f32,
    wind: f32,
    blossoms: f32,
    petals: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var ribsTex: texture_2d<f32>;
@group(0) @binding(2) var budsTex: texture_2d<f32>;

fn tau() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = tau();
    var x: f32 = 1.61*(uniforms.travel-0.5)+0.067*sin(2.0*t);
    var z: f32 = 1.88*(uniforms.approach-0.5)+0.118*cos(3.0*t);
    return vec3f(x,0.653+1.52*uniforms.altitude+0.027*sin(3.0*t),z);
}
fn draw(pixel: vec2f) -> vec4f {
    var page: i32 = i32(floor(pixel.x/96.0));
    var lo: vec2f = (floor(pixel)-vec2f(96.0*f32(page)+48.0,40.0))*0.03125;
    var hi: vec2f = lo+vec2f(0.03125);
    if (lo.x < -1.499) { lo.x = -99.0; }
    if (hi.x > 1.499) { hi.x = 99.0; }
    if (lo.y < -1.249) { lo.y = -99.0; }
    if (hi.y > 1.249) { hi.y = 99.0; }
    var a: vec2f = sqrt(vec2f(1.0)+lo*lo);
    var b: vec2f = sqrt(vec2f(1.0)+hi*hi);
    var bins: vec4f = vec4f(0.0);
    var eye: vec3f = camera();
    for (var k: i32 = 0; k < 4; k++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j < 24; j++) {
            var i: i32 = page*96+k*24+j;
            if (page >= 6) {
                var u: i32 = i-576;
                var bud: vec4f = textureLoad(budsTex,vec2i(0,u),0);
                var e: vec3f = bud.xyz-eye;
                var m: vec3f = textureLoad(budsTex,vec2i(2,u),0).xyz-eye;
                var p: vec3f = textureLoad(budsTex,vec2i(3,u),0).xyz-eye;
                var size: f32 = max(1.82*bud.w+0.017,0.164);
                var stem: f32 = size;
                if (u < 138 && bud.z < 3.51) { stem = max(stem,0.381); }
                var backMin: vec2f = max(m.xy-lo*m.z,p.xy-lo*p.z);
                var backMax: vec2f = max(hi*m.z-m.xy,hi*p.z-p.xy);
                var q: vec2f = min(max(e.xy-lo*e.z+a*size,backMin+a*stem),max(hi*e.z-e.xy+b*size,backMax+b*stem));
                if (min(q.x,q.y) >= -0.0001) { bits = bits | (1u << u32(j)); }
                continue;
            }
            var root: vec4f = textureLoad(ribsTex,vec2i(0,i),0);
            var r: vec3f = root.xyz-eye;
            var s: vec3f = textureLoad(ribsTex,vec2i(1,i),0).xyz-eye;
            var width: f32 = 1.21*root.w;
            var below: vec2f = max(r.xy-lo*r.z,s.xy-lo*s.z)+a*width;
            var above: vec2f = max(hi*r.z-r.xy,hi*s.z-s.xy)+b*width;
            if (min(min(below.x,below.y),min(above.x,above.y)) >= -0.0001) {
                bits = bits | (1u << u32(j));
            }
        }
        bins[k] = f32(bits);
    }
    return bins;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
