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
    incline: f32,
    lift: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var poseTex: texture_2d<f32>;

fn camera() -> vec3f {
    return vec3f(2.717*(uniforms.travel-0.5),2.719+0.93*(uniforms.altitude-0.5),2.19*(uniforms.approach-0.5));
}
fn sun() -> vec3f { return vec3f(-0.213,1.0,0.171); }
fn projectSun(p: vec3f) -> vec2f {
    return (p.xz-p.y*sun().xz-vec2f(0.0,14.31))/12.0;
}
// Tight projected hull rectangles for both direct and shadow rays.
fn draw(pixel: vec2f) -> vec4f {
    var i: i32 = i32(pixel.y);
    var p: vec3f = textureLoad(poseTex,vec2i(0,i),0).xyz;
    var a: vec4f = textureLoad(poseTex,vec2i(1,i),0);
    var b: vec4f = textureLoad(poseTex,vec2i(2,i),0);
    var c: vec4f = textureLoad(poseTex,vec2i(3,i),0);
    var lo: vec2f = vec2f(71.0);
    var hi: vec2f = vec2f(-71.0);
    for (var j: i32 = 0; j<8; j++) {
        var signCorner: vec3f = vec3f(f32(j%2),f32((j/2)%2),f32(j/4))*2.0-vec3f(1.0);
        var world: vec3f = p+signCorner.x*a.xyz*a.w+signCorner.y*b.xyz*b.w+signCorner.z*c.xyz*c.w;
        var q: vec3f = world-camera();
        var s: vec2f = q.xy/(abs(q.xy)+vec2f(max(0.001,q.z)));
        if (pixel.x>1.0) { s = projectSun(world); }
        lo = min(s,lo);
        hi = max(s,hi);
    }
    return vec4f(lo-vec2f(0.00031),hi+vec2f(0.00031));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
