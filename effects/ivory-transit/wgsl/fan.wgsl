// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    sundial: f32,
    moon: f32,
    brine: f32,
    polish: f32,
    encounter: f32,
    exposureLevel: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var profileTex: texture_2d<f32>;

fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn mile() -> f32 { return 144.0*fract(uniforms.time); }
fn camera() -> vec3f {
    var t: f32 = phase();
    return vec3f(0.51*(uniforms.travel-0.5)+0.087*sin(4.0*t),1.473+0.57*(uniforms.altitude-0.5)+0.029*sin(8.0*t),mile());
}
// Project constant extrusion bounds into the cross-section of
// the guideway. Inflate each by the maximum angular error of the bin.
fn draw(pixel: vec2f) -> vec4f {
    var eye: vec2f = camera().xy;
    var angle: f32 = (pixel.x/2048.0-0.5)*6.28318530718;
    var ray: vec2f = vec2f(sin(angle),-cos(angle));
    var side: vec2f = vec2f(-ray.y,ray.x);
    var mask: u32 = 0u;
    for (var k: i32 = 0; k<32; k++) {
        var shape: vec4f = textureLoad(profileTex,vec2i(k,0),0);
        var offset: vec2f = shape.xy-eye;
        var error: f32 = (length(offset)+length(shape.zw))*0.00165+0.00012;
        var nearSide: f32 = abs(dot(side,offset))-dot(abs(side),shape.zw);
        var ahead: f32 = dot(ray,offset)+dot(abs(ray),shape.zw);
        if (nearSide<=error && ahead>=-error) { mask |= 1u<<u32(k); }
    }
    return vec4f(f32(mask&65535u),f32(mask>>16u),0.0,1.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
