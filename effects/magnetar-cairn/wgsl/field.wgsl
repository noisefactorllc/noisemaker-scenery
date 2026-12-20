// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    umbra: f32,
    storm: f32,
    corona: f32,
    current: f32,
    flux: f32,
    lift: f32,
    mercury: f32,
    roughness: f32,
    dustfall: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var debrisTex: texture_2d<f32>;

fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn camera() -> vec3f {
    var t: f32 = clockPhase();
    var x: f32 = 2.18*(uniforms.travel-0.5)+0.366*sin(2.0*t);
    var y: f32 = 1.465+1.76*(uniforms.altitude-0.5)+0.072*sin(t*3.0);
    var z: f32 = 2.99*(uniforms.approach-0.5);
    return vec3f(x,y,z);
}

// Bin conservative perspective bounds in ray-slope space.
fn draw(pixel: vec2f) -> vec4f {
    var g: i32 = i32(floor(pixel.x/96.0));
    var lo: vec2f = (floor(pixel)-vec2f(f32(g)*96.0+48.0,40.0))*0.03125;
    var hi: vec2f = lo+vec2f(0.03125);
    if (lo.x < -1.499) { lo.x = -99.0; }
    if (hi.x > 1.499) { hi.x = 99.0; }
    if (lo.y < -1.249) { lo.y = -99.0; }
    if (hi.y > 1.249) { hi.y = 99.0; }
    var a: vec2f = sqrt(vec2f(1.0)+lo*lo);
    var b: vec2f = sqrt(vec2f(1.0)+hi*hi);
    var eye: vec3f = camera();
    var mask: vec4f = vec4f(0.0);
    for (var k: i32 = 0; k < 4; k++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j < 24; j++) {
            var i: i32 = g*96+k*24+j;
            var item: vec4f = textureLoad(debrisTex,vec2i(0,i),0);
            if (item.w < 0.001) { continue; }
            var rel: vec3f = item.xyz-eye;
            var r: f32 = 1.56*item.w;
            // Signed distances to the tile's four side planes.
            if (i >= 288) { r = item.w; }
            var below: vec2f = rel.xy-lo*rel.z+r*a;
            var above: vec2f = hi*rel.z-rel.xy+r*b;
            if (min(min(below.x,below.y),min(above.x,above.y)) >= -0.0001) {
                bits = bits | (1u << u32(j));
            }
        }
        mask[k] = f32(bits);
    }
    return mask;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
