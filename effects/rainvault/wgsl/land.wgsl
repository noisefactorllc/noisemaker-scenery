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
    wind: f32,
    runnel: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u)) * 2.32830643654e-10;
}

fn noise2(p: vec2f) -> f32 {
    var i: vec2f = floor(p);
    var f: vec2f = fract(p);
    f = f*f*(vec2f(3.0)-2.0*f);
    return mix(mix(hashCell(i),hashCell(i+vec2f(1.0,0.0)),f.x),
               mix(hashCell(i+vec2f(0.0,1.0)),hashCell(i+vec2f(1.0)),f.x),f.y);
}

fn fbm(q: vec2f) -> f32 {
    var p: vec2f = q;
    var a: f32 = 0.51;
    var v: f32 = 0.0;
    for (var i: i32 = 0; i < 6; i++) {
        v += a*noise2(p);
        p = vec2f(1.63*p.x-1.25*p.y,1.25*p.x+1.63*p.y)+vec2f(8.31,3.17);
        a *= 0.5;
    }
    return v;
}

// The creek crosses the fallen shelf before bending toward the clearing.
fn course(z: f32) -> f32 {
    return 0.125*z+0.043*z*z/(1.0+0.034*z)+0.39*sin(z*0.89-0.6)-0.54;
}

fn draw(pixel: vec2f) -> vec4f {
    var p: vec2f = (pixel-vec2f(207.0,32.0))*0.033;
    var seam: f32 = fbm(p*1.4);
    var gravel: f32 = fbm(p*13.1);
    var x: f32 = abs(p.x-course(p.y));
    var shore: f32 = x-0.88+(seam-0.5)*0.82+0.24*sin(p.y*1.8);
    var bed: f32 = -0.119+0.021*p.y+0.12*(seam-0.5);
    var h: f32 = min(0.032,bed)+smoothstep(-0.26,1.96,shore)*(0.18+0.54*seam);
    h += (gravel-0.5)*(0.047+0.041*smoothstep(-0.16,0.64,shore));
    return vec4f(h,gravel,seam,shore);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
