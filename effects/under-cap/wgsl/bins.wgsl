// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    filaments: f32,
    fluting: f32,
    spread: f32,
    undulation: f32,
    transmission: f32,
    dew: f32,
    veil: f32,
    focus: f32,
    aperture: f32,
    drift: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var beadsTex: texture_2d<f32>;

fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }

fn camera() -> vec3f {
    var t: f32 = phase();
    var z: f32 = (uniforms.approach-0.5)*1.131;
    return vec3f(-0.133+0.761*(uniforms.travel-0.5)+0.117*sin(2.0*t),0.611+0.381*uniforms.altitude-0.091*cos(t),z);
}
fn draw(pixel: vec2f) -> vec4f {
    var halfIndex: i32 = i32(pixel.x)/96;
    var eye: vec3f = camera();
    var tile: vec2f = (pixel-vec2f(48.0+96.0*f32(halfIndex),16.0))/24.0;
    var packedWords: vec4f = vec4f(0.0);
    for (var c: i32 = 0; c < 4; c++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j < 14; j++) {
            var i: i32 = 56*halfIndex+14*c+j;
            var bead: vec4f = textureLoad(beadsTex,vec2i(i,0),0);
            var v: vec3f = bead.xyz-eye;
            var delta: vec2f = abs(v.xy-v.z*tile);
            if (max(delta.x,delta.y) < 0.021*v.z+3.71*bead.w) {
                bits = bits | (1u<<u32(j));
            }
        }
        packedWords[c] = f32(bits);
    }
    return packedWords;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
