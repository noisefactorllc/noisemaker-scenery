// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    curve: f32,
    snowline: f32,
    sunburst: f32,
    gold: f32,
    windage: f32,
    needles: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var rootsTex: texture_2d<f32>;

fn clockPhase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn lineZ() -> f32 { return 48.0*fract(uniforms.travel); }

fn camera() -> vec3f {
    var t: f32 = clockPhase();
    var sway: f32 = sin(6.0*t+0.61)*0.025+sin(t*4.0)*0.037;
    return vec3f(-0.218+0.38*(uniforms.approach-0.5)+sway,1.34+0.51*(uniforms.altitude-0.5)+0.013*sin(t*8.0),0.0);
}

fn draw(pixel: vec2f) -> vec4f {
    var lo: vec2f = (floor(pixel)-vec2f(48.0,40.0))*0.03125;
    var hi: vec2f = lo+vec2f(0.03125);
    if (lo.x < -1.499) { lo.x = -99.0; }
    if (hi.x > 1.499) { hi.x = 99.0; }
    if (lo.y < -1.249) { lo.y = -99.0; }
    if (hi.y > 1.249) { hi.y = 99.0; }
    var eye: vec3f = camera();
    var mask: vec4f = vec4f(0.0);
    // Interleave the banks in camera order. Begin in the cell at
    // the wrap, so every candidate at the near end is visited.
    var start: i32 = (i32(floor((lineZ()+45.74)*0.5)))%24;
    for (var k: i32 = 0; k < 4; k++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j < 24; j++) {
            var rank: i32 = k*6+j/4;
            var i: i32 = (j%4)*24+(start+rank)%24;
            var tree: vec4f = textureLoad(rootsTex,vec2i(0,i),0);
            var rel: vec3f = tree.xyz-eye;
            var span: f32 = 0.229*tree.w;
            var nearD: f32 = max(0.001,rel.z-span);
            var farD: f32 = rel.z+span;
            if (farD < 0.03 || rel.z > 44.0) { continue; }
            var a: vec2f = rel.xy-vec2f(span,0.031*tree.w);
            var b: vec2f = rel.xy+vec2f(span,1.023*tree.w);
            var bot: vec2f = min(a/nearD,a/farD);
            var top: vec2f = max(b/nearD,b/farD);
            if (bot.x < hi.x && bot.y < hi.y && top.x >= lo.x && top.y >= lo.y) {
                bits = bits | (1u << u32(j));
            }
        }
        mask[k] = f32(bits);
    }
    return mask;
}

@fragment
fn main(@builtin(position) pos: vec4f) -> @location(0) vec4f { return draw(pos.xy); }
