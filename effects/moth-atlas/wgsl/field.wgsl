// SPDX-FileCopyrightText: 2026 Noise Factor LLC
// SPDX-License-Identifier: MIT

struct Uniforms {
    resolution: vec2f,
    time: f32,
    travel: f32,
    approach: f32,
    altitude: f32,
    flight: f32,
    wingbeat: f32,
    silkTint: f32,
    lanterns: f32,
    mist: f32,
    ripples: f32,
    motes: f32,
    focus: f32,
}
@group(0) @binding(0) var<uniform> uniforms: Uniforms;
@group(0) @binding(1) var bedTex: texture_2d<f32>;

fn phase() -> f32 { return 6.28318530718*fract(uniforms.time); }
fn camera() -> vec3f {
    var a: f32 = phase();
    return vec3f(0.179*(uniforms.travel-0.5)+0.041*sin(2.0*a),0.304+0.091*(uniforms.altitude-0.5)+0.018*sin(a*3.0),0.413*(uniforms.approach-0.5));
}
// Index fungi twice, from the eye and from its mirror below the waterline.
fn draw(pixel: vec2f) -> vec4f {
    var g: i32 = i32(floor(pixel.x/96.0));
    var above: f32 = floor(pixel.y/80.0);
    var lo: vec2f = (floor(pixel)-vec2f(f32(g)*96.0+48.0,80.0*above+24.0))*0.03125;
    var hi: vec2f = lo+vec2f(0.03125);
    if (lo.x < -1.499) { lo.x = -99.0; }
    if (hi.x > 1.499) { hi.x = 99.0; }
    if (lo.y < -0.749) { lo.y = -99.0; }
    if (hi.y > 1.749) { hi.y = 99.0; }
    var eye: vec3f = camera();
    eye.y *= 1.0-2.0*above;
    var mask: vec4f = vec4f(0.0);
    for (var k: i32 = 0; k < 4; k++) {
        var bits: u32 = 0u;
        for (var j: i32 = 0; j < 24; j++) {
            var i: i32 = g*96+k*24+j;
            var stalk: vec4f = textureLoad(bedTex,vec2i(0,i),0);
            var cap: vec4f = textureLoad(bedTex,vec2i(1,i),0);
            var a: vec3f = stalk.xyz-eye;
            var b: vec3f = cap.xyz-eye;
            var u: vec2f = a.xy/max(0.0001,a.z);
            var w: vec2f = b.xy/max(0.0001,b.z);
            var r: f32 = 1.531*stalk.w;
            if (g>1) { r = 1.331*stalk.w; }
            var padding: vec2f = r*(vec2f(1.0)+abs(w))/max(0.031,b.z-r);
            var footWidth: f32 = r;
            if (g<2) { footWidth = 0.781*stalk.w; }
            var bark: vec2f = footWidth*(vec2f(1.0)+abs(u))/max(0.031,a.z-footWidth);
            var bot: vec2f = min(u-bark,w-padding);
            var top: vec2f = max(u+bark,w+padding);
            if (min(a.z-footWidth,b.z-r)<0.029) { bot = vec2f(-100.0); top = vec2f(100.0); }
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
