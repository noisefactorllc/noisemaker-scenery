// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    corrosion: f32,
    mistDepth: f32,
    wetness: f32,
    cutting: f32,
    sprayMist: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var embersTex: texture_2d<f32>;

fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn yard() -> f32 { return 48.0*fract(uniforms.travel); }
fn saw(z: f32, scale: f32) -> f32 { return z-scale*floor(z/scale); }

fn camera() -> vec3f {
    var t: f32 = clockPhase();
    return vec3f((uniforms.approach-0.5)*0.831+0.037*sin(5.0*t),1.011+0.571*uniforms.altitude+0.013*sin(16.0*t),yard());
}

fn arcZ(t: f32) -> f32 { return 12.61+0.93*sin(2.0*t); }
fn arcY(t: f32) -> f32 { return 5.617+0.717*cos(2.0*t)+0.147*sin(6.0*t); }

fn arcSource(z: f32, t: f32) -> vec3f {
    return vec3f(5.571,arcY(t),z);
}

fn draw(pixel: vec2f) -> vec4f {
    var t: f32 = clockPhase();
    var eye: vec3f = camera();
    var groupIndex: i32 = i32(pixel.x)/24;
    var row: i32 = i32(pixel.y)/24;
    var cluster: i32 = row/2;
    var mirror: bool = row-2*cluster == 1;
    if (mirror) { eye.y = -eye.y; }
    var z: f32 = saw(arcZ(t)-eye.z+1.0,24.0)-1.0+24.0*f32(cluster);
    if (z < 1.31 || z > 45.01) { return vec4f(0.0); }
    var tile: vec2f = (pixel-24.0*vec2f(f32(groupIndex),f32(row)))*0.4375-vec2f(6.5,8.5);
    var src: vec3f = arcSource(z+eye.z,t)-eye;
    var words: vec4f = vec4f(0.0);
    for (var c: i32 = 0; c < 4; c++) {
        var bits: u32 = 0u;
        for (var i: i32 = 0; i < 20; i++) {
            var id: i32 = groupIndex*80+20*c+i;
            var p: vec3f = textureLoad(embersTex,vec2i(id,0),0).xyz+src;
            if (p.z < 0.071) { continue; }
            var uv: vec2f = p.xy*(z/p.z)-src.xy;
            var gap: vec2f = abs(uv-tile);
            var bound: f32 = 0.231+(0.241+0.0061*z)*max(1.0,z/p.z);
            if (mirror) { bound += 0.017*z; }
            if (max(gap.x,gap.y) < bound) { bits = bits | (1u << u32(i)); }
        }
        words[c] = f32(bits);
    }
    return words;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
