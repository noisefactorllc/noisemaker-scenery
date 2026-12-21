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
    curl: f32,
    pulse: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;

fn sat(a: f32) -> f32 { return clamp(a,0.0,1.0); }

fn camera() -> vec3f {
    var t: f32 = 6.28318530718*fract(uniforms.time);
    return vec3f(0.721*(uniforms.travel-0.5)+0.13*cos(t),0.626+0.610*uniforms.altitude+0.097*sin(2.0*t),1.71*(uniforms.approach-0.5));
}

// Intersect a scan plane with the articulated fibers. The bottom half
// is viewed from the reflected eye. Store the tangent for subrow coverage.
fn draw(pixel: vec2f) -> vec4f {
    var strand: i32 = i32(pixel.x);
    var eye: vec3f = camera();
    var row: f32 = pixel.y;
    if (row>=256.0) { row -= 256.0; eye.y = -eye.y; }
    var y: f32 = row/128.0-0.5;
    var a: vec3f = textureLoad(poseTex,vec2i(0,strand),0).xyz-eye;
    var tip: vec3f = textureLoad(poseTex,vec2i(64,strand),0).xyz-eye;
    var b: vec3f = tip;
    var dy: f32 = y-tip.y/tip.z;
    if (dy< -0.061 || y>a.y/a.z+0.018) { return vec4f(99.0,0.0,0.0,0.0); }
    var i: i32 = 0;
    for (var j: i32 = 32; j>=1; j = j/2) {
        var p: vec3f = textureLoad(poseTex,vec2i(i+j,strand),0).xyz-eye;
        if (p.y>p.z*y) { a = p; i += j; }
        else { b = p; }
    }
    var high: vec2f = a.xy/a.z;
    var low: vec2f = b.xy/b.z;
    var inv: f32 = 1.0/max(0.00001,high.y-low.y);
    var tangent: f32 = (high.x-low.x)*inv;
    var f: f32 = sat((y-low.y)*inv);
    var z: f32 = 1.0/mix(1.0/b.z,1.0/a.z,f);
    var x: f32 = low.x+(y-low.y)*tangent;
    if (dy<0.0) { x = low.x; tangent = 0.0; }
    return vec4f(x,tangent,z,dy);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
