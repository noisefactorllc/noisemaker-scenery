// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    bloom: f32,
    fracture: f32,
    fissure: f32,
    power: f32,
    current: f32,
    spores: f32,
    focus: f32,
    hue: f32,
    gloss: f32,
    halo: f32,
    trailIntensity: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;

fn hashCell(p: vec2f) -> f32 {
    var h: u32 = (u32(i32(p.x))*1597334677u) ^ (u32(i32(p.y))*3812015801u);
    h = (h ^ (h >> 16u))*2246822519u;
    h = (h ^ (h >> 13u))*3266489917u;
    return f32(h ^ (h >> 16u))*2.32830643654e-10;
}

// Each spark follows its own looping orbit, with independent phases,
// frequencies and direction. Adjacent search regions overlap so sparks
// can cross their boundaries without clipping the head or its wake.
fn orbit(id: vec2f, a: f32, b: f32, phase: f32) -> vec2f {
    var r: f32 = hashCell(id+vec2f(43.0,97.0));
    var s: f32 = hashCell(id+vec2f(89.0,13.0));
    var rate: vec2f = floor(vec2f(5.0)+11.0*vec2f(r,s));
    var arc: vec2f = sin(rate*phase+6.2831853*vec2f(a,b));
    return 0.49*arc+0.14*sin(phase*vec2f(2.0,3.0)+6.2831853*vec2f(s,r));
}


// Cache adjacent samples together. A spark and its wake use the same
// trajectory, including when the history reaches across the loop seam.
fn draw(pixel: vec2f) -> vec4f {
    var cell: vec2f = floor(pixel);
    var bandRow: f32 = floor(cell.y/128.0);
    var halfBand: f32 = floor(cell.x/64.0);
    var age: f32 = 2.0*bandRow+halfBand;
    var id: vec2f = cell-vec2f(64.0*halfBand,128.0*bandRow);
    var a: f32 = hashCell(id+vec2f(7.0,39.0));
    var b: f32 = hashCell(id+vec2f(61.0,11.0));
    var phase: f32 = 6.28318530718*fract(uniforms.time)-age*0.016;
    return vec4f(orbit(id,a,b,phase),orbit(id,a,b,phase-0.016));
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
