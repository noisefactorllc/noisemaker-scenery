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
@group(0) @binding(1) var shapeTex: texture_2d<f32>;

// Tight world bounds follow the moving children. Both primary rays and
// reflections can skip an entire branch without losing detached fragments.
fn draw(pixel: vec2f) -> vec4f {
    var row: i32 = i32(pixel.y);
    var lo: vec3f = vec3f(1000.0);
    var hi: vec3f = vec3f(-1000.0);
    // The upper level groups whole crowns and neighbouring root clusters.
    // Bound each group by its moving spheres in the same pass as the leaves.
    if (row >= 172) {
        var begin: i32 = (row-172)*240;
        var end: i32 = begin+240;
        if (row >= 177) {
            begin = 1200+(row-177)*52;
            end = min(begin+52,1486);
        }
        for (var i: i32 = begin; i < end; i++) {
            var sphere: vec4f = textureLoad(shapeTex,vec2i(0,i),0);
            var radius: vec3f = vec3f(sqrt(sphere.w)+0.002);
            lo = min(lo,sphere.xyz-radius);
            hi = max(hi,sphere.xyz+radius);
        }
        if (pixel.x < 1.0) { return vec4f(lo,0.0); }
        return vec4f(hi,0.0);
    }

    var first: i32 = row*8;
    var count: i32 = 8;
    if (row >= 150) { first = 1200+(row-150)*13; count = 13; }
    for (var j: i32 = 0; j < 13; j++) {
        if (j >= count) { break; }
        var i: i32 = first+j;
        var center: vec3f = textureLoad(shapeTex,vec2i(0,i),0).xyz;
        var U: vec4f = textureLoad(shapeTex,vec2i(1,i),0);
        var V: vec4f = textureLoad(shapeTex,vec2i(2,i),0);
        var W: vec4f = textureLoad(shapeTex,vec2i(3,i),0);
        var shear: f32 = 0.39*sin(13.0*U.w);
        var side: vec3f = (U.xyz-shear*V.xyz)*W.w;
        var tip: vec3f = V.xyz*V.w*V.w-side*(shear*W.w);
        var extent: vec3f = max(abs(tip),max(abs(side*W.w),abs(W.xyz)*(W.w*W.w/1.9881)))+vec3f(0.002);
        lo = min(lo,center-extent);
        hi = max(hi,center+extent);
    }
    if (pixel.x < 1.0) { return vec4f(lo,0.0); }
    return vec4f(hi,0.0);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
