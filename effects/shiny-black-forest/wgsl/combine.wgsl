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
@group(0) @binding(1) var reefTex: texture_2d<f32>;
@group(0) @binding(2) var trailTex: texture_2d<f32>;

fn draw(pixel: vec2f) -> vec4f {
    var sceneColor: vec4f = textureLoad(reefTex,vec2i(pixel),0);
    var dims: vec2i = vec2i(textureDimensions(trailTex,0));
    var pos: vec2f = pixel*vec2f(dims)/uniforms.resolution-vec2f(0.5);
    var base: vec2i = vec2i(floor(pos));
    var light: vec3f = vec3f(0.0);
    var weight: f32 = 0.0;
    for (var j: i32 = 0; j < 2; j++) {
        for (var i: i32 = 0; i < 2; i++) {
            var tap: vec2i = base+vec2i(i,j);
            var path: vec4f = textureLoad(trailTex,clamp(tap,vec2i(0),dims-vec2i(1)),0);
            var f: vec2f = vec2f(1.0)-abs(pos-vec2f(tap));
            var w: f32 = f.x*f.y/(1.0+4.0*abs(path.a-sceneColor.a));
            light += w*path.rgb;
            weight += w;
        }
    }
    return vec4f(sceneColor.rgb+light/max(0.08,weight),sceneColor.a);
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
